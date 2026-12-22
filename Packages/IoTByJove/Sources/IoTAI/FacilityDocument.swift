import Foundation
import IoTByJove
import IoTFacilities
import SBJStructure

/// The read-only structural document uses the actual configuration.
/// A topology revision invalidates disclosed paths when the discovery or
/// connection ownership changes. Values are read live by the semantic actor.
@MainActor
final class FacilityDocument<Root: AnyObject & SBJStructured> {
	private struct Member: Equatable {
		let incarnation: UUID
		let name: String
		let state: ConnectionState
		let leaseRevision: UInt64
	}

	private let source: @MainActor () -> (Root, FacilityRepository)?
	private weak var previousRoot: Root?
	private var documentID = UUID().uuidString
	private var revision = 0
	private var members: [Member]?

	init(source: @escaping @MainActor () -> (Root, FacilityRepository)?) {
		self.source = source
	}

	func read() -> SBJStructuralDocument<Root>? {
		guard let (root, repository) = source() else {
			members = nil
			return nil
		}
		if previousRoot !== root {
			previousRoot = root
			documentID = UUID().uuidString
			revision = 0
			members = nil
		}
		let current = repository.facilities.map {
			Member(
				incarnation: $0.incarnation,
				name: $0.name,
				state: $0.connectionState,
				leaseRevision: $0.leaseRevision
			)
		}
		if current != members {
			members = current
			revision += 1
		}
		return .init(id: documentID, revision: revision, content: root)
	}
}
