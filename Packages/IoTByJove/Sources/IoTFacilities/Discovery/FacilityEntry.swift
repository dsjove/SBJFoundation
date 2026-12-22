import Foundation
import IoTByJove
import Observation
import SBJLocalization

/// Selection identity belongs to the scanner registration, device and logical
/// facility together. Each incarnation gets an independent ownership token.
@MainActor
@Observable
public final class FacilityEntry: Identifiable, Hashable {
	public struct ID: Hashable, Sendable {
		public let scanner: UUID
		public let device: UUID
		public let facility: UUID
	}

	public nonisolated let id: ID
	public let facility: any Facility
	public let presentation: FacilityPresentation?
	private let link: FacilityConnection
	package let incarnation = UUID()
	private var leaseGeneration: UInt64 = 0
	package var leaseRevision: UInt64 { leaseGeneration }
	private var owner: UUID { incarnation }
	@ObservationIgnored private var removalObservers: [UUID: @MainActor () -> Void] = [:]
	public private(set) var isRemoved = false
	public private(set) var isActive = false
	var hasConnectionOwner: Bool { link.isLeased }
	public var name: String { facility.name }
	public var names: DeviceNames { facility.names }
	public var nomenclature: SBJNomenclature { facility.nomenclature }
	public var connectionState: ConnectionState {
		isRemoved ? .disconnected() : link.state
	}

	init(
		scanner: UUID,
		device: UUID,
		definition: FacilityDefinition
	) {
		let model = definition.facility
		presentation = definition.presentation
		id = ID(scanner: scanner, device: device, facility: model.id)
		facility = model
		link = model.connection
	}

	public func connect() {
		guard !isRemoved else { return }
		if !isActive { leaseGeneration &+= 1 }
		isActive = true
		link.acquire(owner)
	}

	public func disconnect() {
		guard isActive else { return }
		leaseGeneration &+= 1
		isActive = false
		link.release(owner)
	}

	/// Returns false when this operation is unavailable. Dispatch does not
	/// establish acknowledgement or measured output.
	@discardableResult
	public func fullStop() -> Bool {
		guard !isRemoved, let stoppable = facility as? any StoppableFacility else { return false }
		stoppable.fullStop()
		return true
	}

	func observeRemoval(_ key: UUID, action: @escaping @MainActor () -> Void) {
		if isRemoved { action() } else { removalObservers[key] = action }
	}

	func forgetRemoval(_ key: UUID) {
		removalObservers[key] = nil
	}

	func remove() {
		guard !isRemoved else { return }
		isRemoved = true
		let observers = Array(removalObservers.values)
		removalObservers.removeAll()
		for observer in observers { observer() }
		facility.didRemove()
		disconnect()
	}

	public nonisolated static func == (lhs: FacilityEntry, rhs: FacilityEntry) -> Bool {
		lhs.id == rhs.id
	}

	public nonisolated func hash(into hasher: inout Hasher) {
		hasher.combine(id)
	}
}
