import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// An application-defined typed group of capabilities. The connection owns
/// hardware lifetime. The component type expresses availability: stable
/// members for resolved assemblies, optional live members for a BLE session.
@MainActor
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class ComponentFacility<Components>: FacilityStatusProviding, FacilityOperationalReporting, FacilityConnectionControlling, @MainActor SBJProspectiveInvariantCheckable {
    @SBJExclude public var connectionAdmission: ((Bool) -> Bool)?
    @SBJExclude public var connectionRequest: ((Bool) -> Void)?

    private static var connectedNomenclature: SBJNomenclature {
        .init(title: "Connected", summary: "Observed connection state. Set true to connect or false to disconnect through the facility host. A request is not confirmation of connection.")
    }
    public var connected: Bool {
        get { connectionState == .connected }
        set { if connectionAdmission?(newValue) == true { connectionRequest?(newValue) } }
    }

    public func precheck<Value>(_ property: KeyPath<ComponentFacility<Components>, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\ComponentFacility<Components>.connected as AnyKeyPath), let requested = value as? Bool else {
            throw SBJProspectiveTransactionError.unsupportedValidation
        }
        try validateConnectionRequest(requested, at: path)
    }

	public let id: UUID
	public let names: DeviceNames
	public let bleDevice: BLEDevice?
	@SBJExclude public let icon: FacilityIcon
	@SBJExclude public let connection: FacilityConnection
	public let autoConnects: Bool
	private let title: String?
	private let current: @MainActor () -> Components
	private let generation: @MainActor () -> UUID?
	private let describe: @MainActor (Components) -> DeviceStatus
	private let observe: (@MainActor (Components) -> FacilityOperationalStatus)?

	public var components: Components { current() }
	public var componentGeneration: UUID? { generation() }
	public var connectionState: ConnectionState { connection.state }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var name: String { title.map { names.displayName + " · " + $0 } ?? names.displayName }

	public convenience init(
		id: UUID,
		names: DeviceNames,
		components: Components,
		connection: FacilityConnection,
		icon: FacilityIcon = .generic,
		autoConnects: Bool = false,
		report: @escaping @MainActor (Components) -> DeviceStatus = { _ in DeviceStatus() }
	) {
		self.init(
			id: id, names: names, device: nil, title: nil, connection: connection,
			icon: icon, autoConnects: autoConnects, current: { components },
			generation: { nil }, describe: report, observe: nil
		)
	}

	init(
		id: UUID,
		names: DeviceNames,
		device: BLEDevice?,
		title: String?,
		connection: FacilityConnection,
		icon: FacilityIcon,
		autoConnects: Bool,
		current: @escaping @MainActor () -> Components,
		generation: @escaping @MainActor () -> UUID?,
		describe: @escaping @MainActor (Components) -> DeviceStatus,
		observe: (@MainActor (Components) -> FacilityOperationalStatus)?
	) {
		self.id = id
		self.names = names
		bleDevice = device
		self.title = title
		self.connection = connection
		self.icon = icon
		self.autoConnects = autoConnects
		self.current = current
		self.generation = generation
		self.describe = describe
		self.observe = observe
	}

	@SBJExclude public var deviceStatus: DeviceStatus {
		var status = describe(components)
		status.setNames(names)
		status.connection = connection.state.presentedValue
		return status
	}

	@SBJExclude public var operationalStatus: FacilityOperationalStatus {
		if let observe { return observe(components) }
		let status = deviceStatus
		return .init(outputs: status.requestedOutputs, battery: status.battery)
	}
}
