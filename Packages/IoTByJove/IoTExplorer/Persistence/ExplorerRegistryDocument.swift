#if !os(watchOS)
import Foundation
import Observation
import IoTFacilities
import SBJDocuments

/// Domain state is independent of any scanner or connection session.
nonisolated struct ExplorerRegistrySnapshot: PackageDocumentSnapshot, Codable {
	var schemaVersion = 1
	var id: String
	var name: String
	var modifiedAt: Date
	var migratedLegacy = false
	// Optional for backward compatibility with packages saved before debug seeding.
	var seededDebugRegistry: Bool? = nil
	var seededDebugStations: [FacilityRegistryBinding]? = nil
	var records: [FacilityRegistryRecord] = []
	// Read-time migration flag, not document state. Never decode old observations.
	var needsLegacyObservationCleanup = false
	var pngResources: [UUID] = []

	private enum CodingKeys: String, CodingKey {
		case schemaVersion, id, name, modifiedAt, migratedLegacy
		case seededDebugRegistry, seededDebugStations, records, pngResources
		// Retain an empty compatibility key for older version-1 readers.
		case sightings
	}

	init(id: String, name: String, modifiedAt: Date) {
		self.id = id
		self.name = name
		self.modifiedAt = modifiedAt
	}

	init(from decoder: Decoder) throws {
		let values = try decoder.container(keyedBy: CodingKeys.self)
		schemaVersion = try values.decode(Int.self, forKey: .schemaVersion)
		id = try values.decode(String.self, forKey: .id)
		name = try values.decode(String.self, forKey: .name)
		modifiedAt = try values.decode(Date.self, forKey: .modifiedAt)
		migratedLegacy = try values.decode(Bool.self, forKey: .migratedLegacy)
		seededDebugRegistry = try values.decodeIfPresent(Bool.self, forKey: .seededDebugRegistry)
		seededDebugStations = try values.decodeIfPresent([FacilityRegistryBinding].self, forKey: .seededDebugStations)
		records = try values.decode([FacilityRegistryRecord].self, forKey: .records)
		pngResources = try values.decode([UUID].self, forKey: .pngResources)
		if values.contains(.sightings) {
			// Inspect only the container shape/count. Never deserialize readings.
			let legacy = try? values.nestedUnkeyedContainer(forKey: .sightings)
			needsLegacyObservationCleanup = legacy?.count != 0
		}
	}

	func encode(to encoder: Encoder) throws {
		var values = encoder.container(keyedBy: CodingKeys.self)
		try values.encode(schemaVersion, forKey: .schemaVersion)
		try values.encode(id, forKey: .id)
		try values.encode(name, forKey: .name)
		try values.encode(modifiedAt, forKey: .modifiedAt)
		try values.encode(migratedLegacy, forKey: .migratedLegacy)
		try values.encodeIfPresent(seededDebugRegistry, forKey: .seededDebugRegistry)
		try values.encodeIfPresent(seededDebugStations, forKey: .seededDebugStations)
		try values.encode(records, forKey: .records)
		try values.encode(pngResources, forKey: .pngResources)
		// Older app versions require this array. It is always empty; the
		// installation format no longer contains any observation data.
		try values.encode([String](), forKey: .sightings)
	}
}

/// SBJDocuments invokes file codecs off the main actor; the live document
/// is managed by its main-actor library. Only immutable snapshots leave it.
@Observable
nonisolated final class ExplorerRegistryDocument: PackageDocument {
	private(set) var snapshot: ExplorerRegistrySnapshot
	@ObservationIgnored private(set) var restoreGeneration = 0
	@ObservationIgnored var didRestore: (@MainActor @Sendable (Int, ExplorerRegistrySnapshot) -> Void)?

	var id: String { snapshot.id }
	var name: String { snapshot.name }
	var modifiedAt: Date { snapshot.modifiedAt }

	init(restoring state: ExplorerRegistrySnapshot) { snapshot = state }

	func replaceContent(records: [FacilityRegistryRecord], migratedLegacy: Bool = true) {
		snapshot.records = records
		snapshot.needsLegacyObservationCleanup = false
		snapshot.migratedLegacy = migratedLegacy
	}

	#if DEBUG
	func markDebugRegistrySeeded() {
		snapshot.seededDebugRegistry = true
	}

	func markDebugStationSeeded(_ station: FacilityRegistryBinding) {
		var seeded = snapshot.seededDebugStations ?? []
		guard !seeded.contains(station) else { return }
		seeded.append(station)
		snapshot.seededDebugStations = seeded
	}
	#endif

	func restore(from state: ExplorerRegistrySnapshot) {
		precondition(state.id == id)
		snapshot = state
		restoreGeneration += 1
		let generation = restoreGeneration
		if let didRestore {
			Task { @MainActor in didRestore(generation, state) }
		}
	}

	func markModified(at date: Date) { snapshot.modifiedAt = date }
	static func == (lhs: ExplorerRegistryDocument, rhs: ExplorerRegistryDocument) -> Bool { lhs.id == rhs.id }
	static func < (lhs: ExplorerRegistryDocument, rhs: ExplorerRegistryDocument) -> Bool { lhs.id < rhs.id }

	static func makeNewDocument() -> ExplorerRegistryDocument {
		.init(restoring: .init(id: makeDocumentID(), name: "Explorer installation", modifiedAt: .now))
	}
	static func makeDuplicate(of source: ExplorerRegistryDocument, named name: String) -> ExplorerRegistryDocument {
		var state = replacingID(in: source.snapshot, with: makeDocumentID())
		state.name = name
		state.modifiedAt = .now
		state.migratedLegacy = true
		// Copying a document never copies permission to overwrite real hardware.
		for index in state.records.indices { state.records[index].publishesRFIDRegistry = false }
		return .init(restoring: state)
	}
	nonisolated static func makeDocumentID() -> String { UUID().uuidString }
	nonisolated static func isValidUserDocumentID(_ id: String) -> Bool { UUID(uuidString: id) != nil }
	nonisolated static func replacingID(in state: ExplorerRegistrySnapshot, with id: String) -> ExplorerRegistrySnapshot {
		var state = state
		state.id = id
		return state
	}
	nonisolated static func storageLocation(fileManager: FileManager) -> PackageStorageLocation<String> {
		.init(directoryName: "IoTExplorer Installations", packageExtension: "iotinstallation", policy: .local, fileManager: fileManager)
	}
	nonisolated static func validateImportURL(_ url: URL) throws {
		guard url.pathExtension.lowercased() == "iotinstallation" else { throw CocoaError(.fileReadUnsupportedScheme) }
	}
	nonisolated static func prepareImport(_ state: ExplorerRegistrySnapshot) -> ExplorerRegistrySnapshot {
		var state = state
		state.migratedLegacy = true
		for index in state.records.indices { state.records[index].publishesRFIDRegistry = false }
		return state
	}
	nonisolated static func finalizedImport(_ state: ExplorerRegistrySnapshot, asCopy: Bool) -> ExplorerRegistrySnapshot { prepareImport(state) }

	/// JSON metadata and independent PNG resources, keyed by immutable row ID.
	nonisolated static func fileWrapper(for snapshot: ExplorerRegistrySnapshot) throws -> FileWrapper {
		var state = snapshot
		state.records = try FacilityRegistry.validated(state.records)
		var images: [String: FileWrapper] = [:]
		state.pngResources = []
		for index in state.records.indices {
			if let bytes = state.records[index].png {
				state.pngResources.append(state.records[index].id)
				images[state.records[index].id.uuidString + ".png"] = FileWrapper(regularFileWithContents: bytes)
				state.records[index].png = nil
			}
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
		return FileWrapper(directoryWithFileWrappers: [
			"Registry.json": FileWrapper(regularFileWithContents: try encoder.encode(state)),
			"FacilityResources": FileWrapper(directoryWithFileWrappers: images)
		])
	}
	nonisolated static func snapshot(from wrapper: FileWrapper) throws -> ExplorerRegistrySnapshot {
		guard let files = wrapper.fileWrappers,
			let bytes = files["Registry.json"]?.regularFileContents,
			let images = files["FacilityResources"]?.fileWrappers else { throw CocoaError(.fileReadCorruptFile) }
		var state = try JSONDecoder().decode(ExplorerRegistrySnapshot.self, from: bytes)
		guard state.schemaVersion == 1, isValidUserDocumentID(state.id) else { throw CocoaError(.fileReadCorruptFile) }
		guard Set(state.pngResources).count == state.pngResources.count,
			Set(images.keys) == Set(state.pngResources.map { $0.uuidString + ".png" }) else { throw CocoaError(.fileReadCorruptFile) }
		for index in state.records.indices {
			let path = state.records[index].id.uuidString + ".png"
			if let image = images[path] {
				guard let bytes = image.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
				state.records[index].png = bytes
			}
		}
		guard state.pngResources.allSatisfy({ id in state.records.contains { $0.id == id } }) else { throw CocoaError(.fileReadCorruptFile) }
		state.records = try FacilityRegistry.validated(state.records)
		state.pngResources = []
		return state
	}
}
#endif
