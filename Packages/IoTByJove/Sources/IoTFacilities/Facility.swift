import Foundation
import IoTByJove
import Observation
import SBJLocalization

/// An application-defined operational identity. Keep id and connection stable
/// for the lifetime of this instance. Observable names update repository order.
@MainActor
public protocol Facility: AnyObject {
	var id: UUID { get }
	var names: DeviceNames { get }
	var icon: FacilityIcon { get }
	var nomenclature: SBJNomenclature { get }
	var connection: FacilityConnection { get }
	var autoConnects: Bool { get }
	/// Cancel facility-specific work and subscriptions on permanent removal.
	func didRemove()
}

public extension Facility {
	var name: String { names.displayName }
	var icon: FacilityIcon { .generic }
	var nomenclature: SBJNomenclature { .init(title: name) }
	var autoConnects: Bool { true }
	var connectionState: ConnectionState { connection.state }
	func didRemove() {}
}

/// An explicit application action. Stopping outputs and closing a link
/// are distinct operations. The facility owns the vendor-specific stop sequence.
@MainActor
public protocol StoppableFacility: Facility {
	func fullStop()
}

/// Share one instance across all facilities using the same physical session.
/// State always comes from the transport, including progress and failures.
@MainActor
public final class FacilityConnection {
	private let read: @MainActor () -> ConnectionState
	private let open: @MainActor () -> Void
	private let close: @MainActor () -> Void
	private var owners: Set<UUID> = []

	public var state: ConnectionState { read() }

	public init(
		state: @escaping @MainActor () -> ConnectionState,
		connect: @escaping @MainActor () -> Void,
		disconnect: @escaping @MainActor () -> Void
	) {
		read = state
		open = connect
		close = disconnect
	}

	/// A transmitter or other external owner manages this link.
	public convenience init(observing state: @escaping @MainActor () -> ConnectionState) {
		self.init(state: state, connect: {}, disconnect: {})
	}

	func acquire(_ owner: UUID) {
		let first = owners.isEmpty
		let existing = !owners.insert(owner).inserted
		if first || (existing && state.isDisconnected) { open() }
	}

	func release(_ owner: UUID) {
		guard owners.remove(owner) != nil, owners.isEmpty else { return }
		close()
	}
}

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
	public let value: any Facility
	private let link: FacilityConnection
	package let incarnation = UUID()
	private var owner: UUID { incarnation }
	public private(set) var isRemoved = false
	public private(set) var isActive = false
	public var name: String { value.name }
	public var names: DeviceNames { value.names }
	public var nomenclature: SBJNomenclature { value.nomenclature }
	public var connectionState: ConnectionState {
		isRemoved ? .disconnected() : link.state
	}

	init(
		scanner: UUID,
		device: UUID,
		value: any Facility
	) {
		id = ID(scanner: scanner, device: device, facility: value.id)
		self.value = value
		link = value.connection
	}

	public func connect() {
		guard !isRemoved else { return }
		isActive = true
		link.acquire(owner)
	}

	public func disconnect() {
		guard isActive else { return }
		isActive = false
		link.release(owner)
	}

	/// Returns false when this operation is unavailable. Dispatch does not
	/// establish acknowledgement or measured output.
	@discardableResult
	public func fullStop() -> Bool {
		guard !isRemoved, let facility = value as? any StoppableFacility else { return false }
		facility.fullStop()
		return true
	}

	func remove() {
		guard !isRemoved else { return }
		isRemoved = true
		value.didRemove()
		disconnect()
	}

	public nonisolated static func == (lhs: FacilityEntry, rhs: FacilityEntry) -> Bool {
		lhs.id == rhs.id
	}

	public nonisolated func hash(into hasher: inout Hasher) {
		hasher.combine(id)
	}
}
