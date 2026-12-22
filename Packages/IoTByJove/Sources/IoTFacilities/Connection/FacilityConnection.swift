import Foundation
import IoTByJove

/// Share one instance across all facilities using the same physical session.
/// State always comes from the transport, including progress and failures.
@MainActor
public final class FacilityConnection {
	private let read: @MainActor () -> ConnectionState
	private let open: @MainActor () -> Void
	private let close: @MainActor () -> Void
	private var owners: Set<UUID> = []

	public var state: ConnectionState { read() }
	var isLeased: Bool { !owners.isEmpty }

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

	/// Lease every distinct required connection as a group. A group is ready
	/// only when every member is ready; the first failure is retained.
	public convenience init(combining connections: [FacilityConnection]) {
		var seen: Set<ObjectIdentifier> = []
		let links = connections.filter { seen.insert(ObjectIdentifier($0)).inserted }
		let lease = CombinedFacilityLease(links)
		self.init(
			state: {
				let states = links.map(\.state)
				for state in states {
					if case .disconnected(.some(_)) = state { return state }
				}
				if states.contains(where: \.isDisconnected) { return .disconnected() }
				return states.first(where: { $0 != .connected }) ?? .connected
			},
			connect: { lease.acquire() },
			disconnect: { lease.release() }
		)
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

/// A callback can synchronously remove or reacquire an assembly while a group
/// is opening or closing. Do not continue a superseded lease operation.
@MainActor
private final class CombinedFacilityLease {
	private let links: [FacilityConnection]
	private let token = UUID()
	private var revision = UUID()

	init(_ links: [FacilityConnection]) {
		self.links = links
	}

	func acquire() {
		let operation = UUID()
		revision = operation
		for link in links {
			guard revision == operation else { return }
			link.acquire(token)
		}
	}

	func release() {
		let operation = UUID()
		revision = operation
		for link in links.reversed() {
			guard revision == operation else { return }
			link.release(token)
		}
	}
}
