import Foundation
import Observation
import ImageIO
import IoTByJove
import IoTVendors

/// Domain identity, not a BLE route, scanner incarnation, or display label.
/// Names used as identity are deliberately exact and installation-scoped.
public enum FacilityRegistryIdentity: Codable, Hashable, Sendable {
	case rfid(Data)
	case name(String)
	case hardware(namespace: String, value: String)
	case assigned(UUID)

	public var title: String {
		switch self {
			case .rfid(let tag): tag.map { String(format: "%02X", $0) }.joined(separator: " ")
			case .name(let name): name
			case .hardware(let namespace, let value): "\(namespace): \(value)"
			case .assigned(let id): id.uuidString
		}
	}
}

/// A detachable link to existing logical facility composition. A source
/// qualifier is necessary only when a local role ID is reused on several sources.
public struct FacilityRegistryBinding: Codable, Hashable, Sendable {
	public let facility: UUID
	public let sourceDevice: UUID?

	public init(facility: UUID, sourceDevice: UUID? = nil) {
		self.facility = facility
		self.sourceDevice = sourceDevice
	}

	public func matches(facility: UUID, sourceDevice: UUID) -> Bool {
		self.facility == facility && (self.sourceDevice == nil || self.sourceDevice == sourceDevice)
	}

	func overlaps(_ other: Self) -> Bool {
		facility == other.facility && (sourceDevice == nil || other.sourceDevice == nil || sourceDevice == other.sourceDevice)
	}
}

/// The UUID is a permanent document/resource row key, not the registered
/// identity. Explicit re-identification or rebinding never destroys the row.
public struct FacilityRegistryRecord: Identifiable, Codable, Equatable, Sendable {
	public let id: UUID
	public var identity: FacilityRegistryIdentity
	public var binding: FacilityRegistryBinding?
	public var name: String?
	/// A secondary tag, for a facility whose primary identity is not RFID.
	public var secondaryRFID: Data?
	public var matrixBytes: Data?
	public var png: Data?
	/// Explicit authorization for the application's station projection.
	public var publishesRFIDRegistry: Bool

	public init(
		id: UUID = UUID(), identity: FacilityRegistryIdentity = .assigned(UUID()),
		binding: FacilityRegistryBinding? = nil, name: String? = nil,
		secondaryRFID: Data? = nil, matrix: ArduinoR4Matrix? = nil,
		png: Data? = nil, publishesRFIDRegistry: Bool = false
	) {
		self.id = id
		self.identity = identity
		self.binding = binding
		self.name = name
		self.secondaryRFID = secondaryRFID
		matrixBytes = matrix?.pack()
		self.png = png
		self.publishesRFIDRegistry = publishesRFIDRegistry
	}

	public var rfid: Data? {
		if case .rfid(let tag) = identity { return tag }
		return secondaryRFID
	}

	public var matrix: ArduinoR4Matrix? {
		get {
			guard let matrixBytes, matrixBytes.count == 12 else { return nil }
			var cursor = 0
			guard let value = try? ArduinoR4Matrix(unpack: matrixBytes, &cursor), cursor == matrixBytes.count else { return nil }
			return value
		}
		set { matrixBytes = newValue?.pack() }
	}

	public var displayName: String { name ?? identity.title }
}

/// One validated, observable source of registration truth per installation.
/// Neither discovery nor a reader creates or modifies a registration implicitly.
@MainActor
@Observable
public final class FacilityRegistry {
	public enum Conflict: LocalizedError, Equatable {
		case invalidIdentity, invalidRFID, duplicateIdentity, duplicateRFID, duplicateBinding, duplicateRecord, invalidMatrix, invalidPNG, unboundPublisher
		case associationConflict, registrationChanged, identityConflict, imageConflict
		public var errorDescription: String? {
			switch self {
				case .invalidIdentity: "Enter a nonempty stable identity."
				case .invalidRFID: "Enter a nonzero RFID tag of a supported length."
				case .duplicateIdentity: "This registration identity is already in use."
				case .duplicateRFID: "This RFID tag belongs to another registration."
				case .duplicateBinding: "This logical facility is already registered."
				case .duplicateRecord: "Duplicate registration record."
				case .invalidMatrix: "Invalid 12 × 8 matrix image."
				case .invalidPNG: "Use a valid PNG image no larger than 8 MB or 4096 × 4096 pixels."
				case .unboundPublisher: "Associate a facility before configuring it as a registry recipient."
				case .associationConflict: "Only an unbound RFID registration and a facility without another RFID or registry publication permission can be combined."
				case .registrationChanged: "The matching registration changed. Reopen the editor and try again."
				case .identityConflict: "The two registrations have different stable identities."
				case .imageConflict: "The two registrations have different images. Choose the same images or remove the unwanted images before combining."
			}
		}
	}

	public private(set) var records: [FacilityRegistryRecord] = []
	@ObservationIgnored private var observers: [UUID: @MainActor () -> Void] = [:]

	public init() {}

	/// Validates an entire replacement before touching live state.
	public func replace(with proposed: [FacilityRegistryRecord]) throws {
		let normalized = try Self.validated(proposed)
		guard normalized != records else { return }
		records = normalized
		for observer in Array(observers.values) { observer() }
	}

	public func save(_ record: FacilityRegistryRecord) throws {
		var record = record
		var next = records
		if let index = next.firstIndex(where: { $0.id == record.id }) {
			if next[index].binding != record.binding { record.publishesRFIDRegistry = false }
			next[index] = record
		} else { next.append(record) }
		try replace(with: next)
	}

	/// Name is only an explicit association aid. Discovery still never mutates the
	/// registry, and a common name on multiple logical roles remains ambiguous.
	public func nameMatches(_ name: String, discovered: [(name: String, binding: FacilityRegistryBinding)]) -> Set<FacilityRegistryBinding> {
		guard let name = DeviceNames.usable(name) else { return [] }
		var matches = Set(discovered.filter { DeviceNames.usable($0.name) == name }.map { $0.binding })
		for record in records {
			guard let binding = record.binding else { continue }
			if record.name == name { matches.insert(binding) }
			if case .name(let identity) = record.identity, identity == name { matches.insert(binding) }
		}
		return matches
	}

	/// Explicitly combine an RFID draft with an already-registered logical
	/// facility. Keep the RFID row key so its stable configuration/resources stay attached.
	/// Both registrations are replaced atomically; do not discard an existing
	/// stable identity, conflicting image, tag, or publication authorization.
	public func mergeRFIDRegistration(_ draft: FacilityRegistryRecord, with other: FacilityRegistryRecord) throws {
		guard record(id: other.id) == other else { throw Conflict.registrationChanged }
		guard draft.id != other.id, let tag = draft.rfid, other.rfid == nil,
			let binding = other.binding, draft.binding == binding,
			!draft.publishesRFIDRegistry, !other.publishesRFIDRegistry else { throw Conflict.associationConflict }
		if let original = record(id: draft.id) {
			guard original.binding == nil, !original.publishesRFIDRegistry else { throw Conflict.associationConflict }
		}
		var merged = draft
		switch other.identity {
			case .assigned: break
			case .name, .hardware:
				switch draft.identity {
					case .rfid, .assigned:
						merged.identity = other.identity
						merged.secondaryRFID = tag
					default:
						guard draft.identity == other.identity else { throw Conflict.identityConflict }
				}
			case .rfid: throw Conflict.associationConflict
		}
		if let a = draft.matrixBytes, let b = other.matrixBytes, a != b { throw Conflict.imageConflict }
		if let a = draft.png, let b = other.png, a != b { throw Conflict.imageConflict }
		merged.name = DeviceNames.usable(draft.name) ?? other.name
		merged.matrixBytes = draft.matrixBytes ?? other.matrixBytes
		merged.png = draft.png ?? other.png
		var next = records.filter { $0.id != other.id }
		if let index = next.firstIndex(where: { $0.id == merged.id }) {
			next[index] = merged
		} else { next.append(merged) }
		try replace(with: next)
	}

	public func remove(_ id: UUID) {
		guard records.contains(where: { $0.id == id }) else { return }
		records.removeAll { $0.id == id }
		for observer in Array(observers.values) { observer() }
	}

	public func record(id: UUID) -> FacilityRegistryRecord? { records.first { $0.id == id } }
	public func record(tag: Data) -> FacilityRegistryRecord? { records.first { $0.rfid == tag } }
	public func record(facility: UUID, sourceDevice: UUID) -> FacilityRegistryRecord? {
		records.first { $0.binding?.matches(facility: facility, sourceDevice: sourceDevice) == true }
	}
	/// Compatibility lookup for a logical ID with no source qualifier available.
	/// Ambiguous reused role IDs deliberately do not match.
	public func record(facility: UUID) -> FacilityRegistryRecord? {
		let matches = records.filter { $0.binding?.facility == facility }
		return matches.count == 1 ? matches[0] : nil
	}
	public func record(binding: FacilityRegistryBinding) -> FacilityRegistryRecord? {
		if let source = binding.sourceDevice { return record(facility: binding.facility, sourceDevice: source) }
		return record(facility: binding.facility)
	}

	/// A station receives the entire durable table, not a discovery-dependent
	/// subset. nil is not permission to erase a station; [] is an authorized
	/// and saved empty table. The vendor adapter validates its own capacity/UIDs.
	public func arduinoRFIDProjection(
		for recipient: FacilityRegistryBinding,
		persisted: [FacilityRegistryRecord],
		defaultMatrix: ArduinoR4Matrix
	) -> [ArduinoRFIDRegistration]? {
		arduinoRFIDTable(for: recipient, persisted: persisted, defaultMatrix: defaultMatrix,
			defaultIdleMatrix: defaultMatrix)?.entries
	}

	/// The idle image comes from the recipient's saved logical facility record,
	/// independently of whether that facility has its own RFID identity.
	public func arduinoRFIDTable(
		for recipient: FacilityRegistryBinding,
		persisted: [FacilityRegistryRecord],
		defaultMatrix: ArduinoR4Matrix,
		defaultIdleMatrix: ArduinoR4Matrix
	) -> ArduinoRFIDTable? {
		guard let current = record(binding: recipient), current.publishesRFIDRegistry,
			let saved = persisted.first(where: {
				$0.id == current.id && $0.binding == current.binding && $0.publishesRFIDRegistry
			}) else { return nil }
		let entries: [ArduinoRFIDRegistration] = persisted.compactMap { value in
			value.rfid.map { .init(tag: $0, logo: value.matrix ?? defaultMatrix) }
		}
		return .init(entries: entries, idleLogo: saved.matrix ?? defaultIdleMatrix)
	}

	public func record(for entry: FacilityEntry.ID) -> FacilityRegistryRecord? {
		record(facility: entry.facility, sourceDevice: entry.device)
	}

	public func observeChanges(_ receive: @escaping @MainActor () -> Void) -> DeviceSubscription {
		let key = UUID()
		observers[key] = receive
		return DeviceSubscription { [weak self] in self?.observers[key] = nil }
	}

	/// In-memory validation also guards ingestion of persisted documents.
	/// Preserve exact UID bytes, including length and leading zeros.
	public nonisolated static func validated(_ proposed: [FacilityRegistryRecord]) throws -> [FacilityRegistryRecord] {
		var ids = Set<UUID>(), identities = Set<FacilityRegistryIdentity>(), tags = Set<Data>()
		var bindings: [FacilityRegistryBinding] = []
		return try proposed.map { value in
			var value = value
			value.name = DeviceNames.usable(value.name)
			switch value.identity {
				case .name(let name):
					guard let usable = DeviceNames.usable(name) else { throw Conflict.invalidIdentity }
					value.identity = .name(usable)
				case .hardware(let namespace, let id):
					guard let n = DeviceNames.usable(namespace), let v = DeviceNames.usable(id) else { throw Conflict.invalidIdentity }
					value.identity = .hardware(namespace: n, value: v)
				case .rfid:
					guard value.secondaryRFID == nil else { throw Conflict.invalidRFID }
				case .assigned: break
			}
			guard ids.insert(value.id).inserted else { throw Conflict.duplicateRecord }
			guard identities.insert(value.identity).inserted else { throw Conflict.duplicateIdentity }
			if let tag = value.rfid {
				// The generic RFID layer accepts other readers than the UNO's MFRC522.
				guard !tag.isEmpty, tag.count <= CountedBytes.maximumByteCount,
					tag.contains(where: { $0 != 0 }) else { throw Conflict.invalidRFID }
				guard tags.insert(tag).inserted else { throw Conflict.duplicateRFID }
			}
			if let binding = value.binding {
				guard !bindings.contains(where: { $0.overlaps(binding) }) else { throw Conflict.duplicateBinding }
				bindings.append(binding)
			} else if value.publishesRFIDRegistry { throw Conflict.unboundPublisher }
			if value.matrixBytes != nil, value.matrix == nil { throw Conflict.invalidMatrix }
			if let png = value.png {
				guard png.count <= 8 * 1024 * 1024, png.count > 8,
					png.prefix(8).elementsEqual([137, 80, 78, 71, 13, 10, 26, 10]),
					let source = CGImageSourceCreateWithData(png as CFData, nil),
					CGImageSourceGetStatus(source) == .statusComplete,
					let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
					let width = properties[kCGImagePropertyPixelWidth] as? Int,
					let height = properties[kCGImagePropertyPixelHeight] as? Int,
					(1...4096).contains(width), (1...4096).contains(height) else { throw Conflict.invalidPNG }
			}
			return value
		}
	}
}
