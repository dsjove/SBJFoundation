import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// An application-defined typed group of capabilities. The connection owns
/// hardware lifetime. The component type expresses availability: stable
/// members for resolved assemblies, optional live members for a BLE session.
@MainActor
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class ComponentFacility<Components>: FacilityStatusProviding, FacilityOperationalReporting {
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
