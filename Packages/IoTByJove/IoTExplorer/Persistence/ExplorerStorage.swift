import Foundation
import Observation
import IoTByJove
import IoTFacilities
import IoTVendors
#if !os(watchOS)
import SBJDocuments
#endif

/// One application-owned installation, regardless of discovery or window lifetime.
@MainActor
@Observable
final class ExplorerStorage {
	static let shared = ExplorerStorage()
	private(set) var registry: FacilityRegistry
	private(set) var loaded = false
	private(set) var error: String?
	private(set) var saving = false
	private var loading = false
	@ObservationIgnored private var subscriptions: [DeviceSubscription] = []
	@ObservationIgnored private var registryObservers: [UUID: @MainActor () -> Void] = [:]
	private var persistedRecords: [FacilityRegistryRecord] = []
	private var revision = 0
	private var savedRevision = 0
	private var restoring = false
	private var publicationGeneration = 0
	#if !os(watchOS)
	@ObservationIgnored private let library = PackageDocumentLibrary<ExplorerRegistryDocument>()
	@ObservationIgnored private var document: ExplorerRegistryDocument?
	#endif

	private static let defaultLogo = (try? ArduinoR4Matrix(packed: [UInt32(0x0f01f811), 0x80180700, 0x60000060])) ?? ArduinoR4Matrix()
	private static let defaultIdleLogo = (try? ArduinoR4Matrix(packed: [UInt32(0x06009010), 0x82042041, 0x08090060])) ?? ArduinoR4Matrix()
	private static let documentKey = "Explorer.Installation.v1"
	private static let legacyKey = "Explorer.CubeRFID.v1"
	private static let labelKey = "Explorer.ReportedNames.v1"

	private init() {
		let registry = FacilityRegistry()
		self.registry = registry
	}

	var canEdit: Bool {
		#if os(watchOS)
		false
		#else
		loaded
		#endif
	}

	func load() async {
		guard !loaded, !loading else { return }
		loading = true
		defer { loading = false }
		error = nil
		do {
			#if os(watchOS)
			// SBJDocuments does not support watchOS. Retain legacy local
			// registration configuration, never observations or publishing authority.
			let legacy = try Self.legacyRecords()
			try registry.replace(with: legacy)
			#else
			try await library.load()
			let defaults = UserDefaults.standard
			let selected: ExplorerRegistryDocument
			if let id = defaults.string(forKey: Self.documentKey) {
				guard let existing = library.availableDocuments.first(where: { $0.id == id }) else {
					throw StorageError.missingDocument
				}
				selected = try await library.open(existing)
			} else if library.availableDocuments.count == 1, let existing = library.availableDocuments.first {
				selected = try await library.open(existing)
			} else {
				guard library.availableDocuments.isEmpty, library.catalogIssues.isEmpty else { throw StorageError.missingDocument }
				let created = try await library.createDocument()
				selected = try await library.open(created)
			}
			defaults.set(selected.id, forKey: Self.documentKey)
			if !selected.snapshot.migratedLegacy {
				let legacy = try Self.legacyRecords()
				// Only a pristine package may receive the legacy records.
				if selected.snapshot.records.isEmpty {
					selected.replaceContent(records: legacy)
				} else {
					selected.replaceContent(records: selected.snapshot.records)
				}
				library.documentDidChange(selected)
			}
			#if DEBUG
			let firstDebugSeed = selected.snapshot.seededDebugRegistry != true
			let debugRecords = try Self.seedDebugRegistrations(into: selected.snapshot.records, addMissing: firstDebugSeed)
			if firstDebugSeed || debugRecords != selected.snapshot.records {
				selected.replaceContent(records: debugRecords)
				selected.markDebugRegistrySeeded()
				library.documentDidChange(selected)
			}
			#endif
			// Discard old observation payloads without altering registration
			// configuration, publication authority, or seed markers.
			if selected.snapshot.needsLegacyObservationCleanup {
				selected.replaceContent(records: selected.snapshot.records, migratedLegacy: selected.snapshot.migratedLegacy)
				library.documentDidChange(selected)
			}
			// Also retries a failed migration whose live document already has its marker.
			try await library.save(selected)
			document = selected
			try registry.replace(with: selected.snapshot.records)
			persistedRecords = selected.snapshot.records
			publicationGeneration = selected.restoreGeneration
			subscriptions = [
				registry.observeChanges { [weak self] in self?.changed() }
			]
			selected.didRestore = { [weak self] generation, snapshot in
				self?.restoreExternal(generation: generation, snapshot: snapshot)
			}
			observeDocumentConflict()
			#endif
			Self.discardLegacyObservationPreferences()
			loaded = true
		} catch {
			self.error = error.localizedDescription
		}
	}

	private enum StorageError: LocalizedError {
		case missingDocument, invalidLegacy
		var errorDescription: String? {
			switch self {
				case .missingDocument: "The installation document is missing or ambiguous. Restore it before using Explorer."
				case .invalidLegacy: "Legacy RFID registrations could not be migrated. The original data has been retained."
			}
		}
	}

	private struct LegacyBinding: Codable {
		let device: UUID
		let name: String?
		let tag: Data
		let logo: Data?
	}

	private static func legacyRecords() throws -> [FacilityRegistryRecord] {
		let defaults = UserDefaults.standard
		var labels = defaults.dictionary(forKey: labelKey) as? [String: String] ?? [:]
		var records: [FacilityRegistryRecord] = []
		if let data = defaults.data(forKey: legacyKey) {
			let legacy = try JSONDecoder().decode([LegacyBinding].self, from: data)
			for item in legacy {
				let label = DeviceNames.usable(labels.removeValue(forKey: item.device.uuidString)) ?? item.name
				var record = FacilityRegistryRecord(identity: .rfid(item.tag), binding: .init(facility: item.device), name: label)
				record.matrixBytes = item.logo
				records.append(record)
			}
		}
		for (id, label) in labels {
			guard let device = UUID(uuidString: id) else { throw StorageError.invalidLegacy }
			records.append(.init(identity: .assigned(UUID()),
				binding: .init(facility: device), name: label))
		}
		return try FacilityRegistry.validated(records)
	}


	/// Remove only the retired observation field in old local preferences.
	/// Keep all other legacy data, and do not modify unreadable preferences.
	private static func discardLegacyObservationPreferences() {
		let defaults = UserDefaults.standard
		guard let data = defaults.data(forKey: legacyKey),
			var rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]],
			rows.contains(where: { $0.keys.contains("seen") }) else { return }
		for index in rows.indices { rows[index].removeValue(forKey: "seen") }
		if let cleaned = try? JSONSerialization.data(withJSONObject: rows) {
			defaults.set(cleaned, forKey: legacyKey)
		}
	}

	#if DEBUG && !os(watchOS)
	/// Original TrainStation config.h registrations. The all-zero row in C++
	/// was the unknown-tag fallback, not a registration. Keep the exact logical
	/// images and UID bytes. Correct the locomotive's old debug name without
	/// replacing custom records or resurrecting previously removed seed rows.
	private static func seedDebugRegistrations(into existing: [FacilityRegistryRecord], addMissing: Bool) throws -> [FacilityRegistryRecord] {
		let seeds: [(tag: Data, name: String, words: [UInt32])] = [
			(Data([0xC0, 0x05, 0x1F, 0x3B]), "Maersk", [0xE07F0FD9, 0xBCF3CF3C, 0x63C63C63]),
			(Data([0xF0, 0xBE, 0x1F, 0x3B]), "58OO8", [0x20440280, 0x1801A658, 0x6149230C])
		]
		var records = existing
		for seed in seeds {
			if let index = records.firstIndex(where: { $0.rfid == seed.tag }) {
				// This corrects only the requested legacy name on its known tag.
				if seed.name == "58OO8", records[index].name == "8OO8" || records[index].name == "8008" {
					records[index].name = seed.name
				}
				continue
			}
			guard addMissing else { continue }
			let matrix = try ArduinoR4Matrix(packed: seed.words)
			records.append(FacilityRegistryRecord(identity: .rfid(seed.tag), name: seed.name, matrix: matrix))
		}
		return try FacilityRegistry.validated(records)
	}

	/// A station's stable logical binding is known only when its session is ready.
	/// One seed per document/binding, including installations seeded previously.
	func seedDebugStation(_ station: FacilityRegistryBinding) {
		guard loaded, let document, !(document.snapshot.seededDebugStations ?? []).contains(station) else { return }
		var record = registry.record(binding: station) ?? FacilityRegistryRecord(
			binding: .init(facility: station.facility,
				sourceDevice: station.facility == station.sourceDevice ? nil : station.sourceDevice)
		)
		do {
			if record.matrix == nil {
				record.matrix = Self.defaultIdleLogo
				try registry.save(record)
			}
			document.markDebugStationSeeded(station)
			changed()
		} catch { self.error = error.localizedDescription }
	}
	#endif

	/// A projected role gets its own label instead of mutating the shared BLE device.
	func saveReportedName(_ name: String?, entry: FacilityEntry.ID) {
		guard canEdit else { return }
		let name = DeviceNames.usable(name)
		guard let existing = registry.record(for: entry) else {
			guard let name else { return }
			let record = FacilityRegistryRecord(binding: .init(facility: entry.facility,
				sourceDevice: entry.facility == entry.device ? nil : entry.device), name: name)
			do { try registry.save(record) } catch { self.error = error.localizedDescription }
			return
		}
		var record = existing
		record.name = name
		do { try registry.save(record) } catch { self.error = error.localizedDescription }
	}

	/// Authorization is explicit and belongs to the logical station registration.
	func authorizeStation(_ entry: FacilityEntry.ID, enabled: Bool) {
		guard canEdit else { return }
		if !enabled && registry.record(for: entry) == nil { return }
		var record: FacilityRegistryRecord = registry.record(for: entry) ?? FacilityRegistryRecord(
			binding: .init(facility: entry.facility, sourceDevice: entry.facility == entry.device ? nil : entry.device)
		)
		record.publishesRFIDRegistry = enabled
		do { try registry.save(record) } catch { self.error = error.localizedDescription }
	}

	func stationAuthorized(_ station: FacilityRegistryBinding) -> Bool {
		guard canEdit, let current = registry.record(binding: station),
			current.publishesRFIDRegistry else { return false }
		return true
	}

	/// nil is unavailable or not authorized; a table with zero entries is
	/// intentional and still carries the station's own idle image.
	func stationRegistrations(for station: FacilityRegistryBinding) -> ArduinoRFIDTable? {
		#if !os(watchOS)
		guard let document, document.restoreGeneration == publicationGeneration,
			library.externalConflict(for: document.id) == nil else { return nil }
		#endif
		guard stationAuthorized(station) else { return nil }
		return registry.arduinoRFIDTable(for: station, persisted: persistedRecords,
			defaultMatrix: Self.defaultLogo, defaultIdleMatrix: Self.defaultIdleLogo)
	}

	func observeRegistrations(_ receive: @escaping @MainActor () -> Void) -> DeviceSubscription {
		let id = UUID()
		registryObservers[id] = receive
		receive()
		return DeviceSubscription { [weak self] in self?.registryObservers[id] = nil }
	}

	private func notifyObservers() {
		for observer in Array(registryObservers.values) { observer() }
	}

	private func changed() {
		#if !os(watchOS)
		guard loaded, !restoring else { return }
		revision += 1
		// Revocations stop pending transfers immediately. New tables only leave
		// the app after the package's save barrier completes.
		notifyObservers()
		save()
		#endif
	}

	func save() {
		#if !os(watchOS)
		guard loaded, !saving, revision != savedRevision else { return }
		saving = true
		Task { @MainActor [weak self] in await self?.persist() }
		#endif
	}

	#if !os(watchOS)
	private func observeDocumentConflict() {
		guard let document else { return }
		let conflict = withObservationTracking {
			library.externalConflict(for: document.id)
		} onChange: { [weak self] in
			Task { @MainActor in self?.observeDocumentConflict() }
		}
		if conflict != nil {
			error = "The installation changed externally. Reopen Explorer before publishing."
			notifyObservers()
		}
	}

	private func restoreExternal(generation: Int, snapshot: ExplorerRegistrySnapshot) {
		guard let document, document.restoreGeneration == generation else { return }
		// External changes cannot silently create new hardware publishing authority.
		restoring = true
		persistedRecords = []
		publicationGeneration = generation
		notifyObservers()
		do {
			var records = snapshot.records
			for index in records.indices { records[index].publishesRFIDRegistry = false }
			try registry.replace(with: records)
			restoring = false
			changed()
		} catch {
			restoring = false
			self.error = error.localizedDescription
		}
	}

	private func persist() async {
		defer {
			saving = false
			if error == nil && savedRevision != revision { save() }
		}
		guard let document else { return }
		while savedRevision != revision {
			let target = revision
			guard library.externalConflict(for: document.id) == nil,
				document.restoreGeneration == publicationGeneration else {
				error = "The installation changed externally. Reopen Explorer before publishing."
				notifyObservers()
				return
			}
			let records = registry.records
			#if DEBUG
			let registryChanged = records != persistedRecords
			if registryChanged {
				print("[RFID registry] Saving installation revision \(target): \(records.filter { $0.rfid != nil }.count) RFID tags, \(records.filter { $0.publishesRFIDRegistry }.count) recipients")
			}
			#endif
			let generation = document.restoreGeneration
			document.replaceContent(records: records)
			library.documentDidChange(document)
			do {
				try await library.save(document)
				guard document.restoreGeneration == generation else { return }
				savedRevision = target
				persistedRecords = records
				#if DEBUG
				if registryChanged { print("[RFID registry] Installation revision \(target) saved") }
				#endif
				error = nil
				notifyObservers()
			} catch {
				#if DEBUG
				print("[RFID registry] Installation save failed: \(error.localizedDescription)")
				#endif
				self.error = error.localizedDescription
				notifyObservers()
				return
			}
		}
	}
	#endif
}
