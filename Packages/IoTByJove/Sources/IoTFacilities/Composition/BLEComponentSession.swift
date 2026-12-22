import Foundation
import IoTByJove
import Observation
import SBJStructure

/// Physical BLE lifetime; all logical facility projections lease the same link.
/// Components are absent before activation and after final release.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class BLEComponentSession<Components> {
	public let device: BLEDevice
	public private(set) var components: Components?
	private let make: @MainActor (BLEComponentScope) -> Components
	private var scope: BLEComponentScope?

	@ObservationIgnored private var storedConnection: FacilityConnection?
	@SBJExclude public var connection: FacilityConnection {
		if let storedConnection { return storedConnection }
		let link = FacilityConnection(
			state: { [device] in device.connectionState },
			connect: { [weak self] in self?.open() },
			disconnect: { [weak self] in self?.close() }
		)
		storedConnection = link
		return link
	}

	public init(device: BLEDevice, make: @escaping @MainActor (BLEComponentScope) -> Components) {
		self.device = device
		self.make = make
	}

	/// For an adapter whose teardown needs the complete component group.
	public convenience init(
		device: BLEDevice,
		make: @escaping @MainActor (BLEDevice) -> Components,
		invalidate: @escaping @MainActor (Components) -> Void
	) {
		self.init(device: device) { scope in
			scope.own(make(scope.device), invalidate: invalidate)
		}
	}

	private func clear() {
		let previous = scope
		scope = nil
		components = nil
		previous?.release()
	}

	private func open() {
		guard device.connectionState.isDisconnected else { return }
		clear()
		guard storedConnection?.isLeased == true else { return }
		let scope = BLEComponentScope(device: device)
		self.scope = scope
		let value = make(scope)
		guard self.scope === scope, scope.isActive else { return }
		components = value
		guard self.scope === scope, scope.isActive else { return }
		device.connect()
	}

	private func close() {
		clear()
		device.disconnect()
	}
}

public extension BLEComponentSession {
	func facility(
		icon: FacilityIcon = .generic,
		report: @escaping @MainActor (Components) -> FacilityOperationalStatus = { _ in .init() }
	) -> ComponentFacility<Components?> {
		facility(id: device.id, title: nil, icon: icon, project: \.self, report: report)
	}

	func facility<Subset>(
		id: UUID,
		title: String,
		icon: FacilityIcon = .generic,
		components project: KeyPath<Components, Subset>,
		report: @escaping @MainActor (Subset) -> FacilityOperationalStatus = { _ in .init() }
	) -> ComponentFacility<Subset?> {
		facility(id: id, title: title, icon: icon, project: project, report: report)
	}

	private func facility<Subset>(
		id: UUID,
		title: String?,
		icon: FacilityIcon,
		project: KeyPath<Components, Subset>,
		report: @escaping @MainActor (Subset) -> FacilityOperationalStatus
	) -> ComponentFacility<Subset?> {
		ComponentFacility(
			id: id, names: device.names, device: device, title: title,
			connection: connection, icon: icon, autoConnects: false,
			current: { self.components.map { $0[keyPath: project] } },
			generation: { self.scope?.id },
			describe: { _ in DeviceStatus() },
			observe: { [device] components in
				guard device.connectionState == .connected, let components else { return .init() }
				return report(components)
			}
		)
	}
}
