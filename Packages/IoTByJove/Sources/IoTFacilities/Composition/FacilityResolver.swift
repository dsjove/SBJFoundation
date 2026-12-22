import Foundation

/// Resolve declared hardware roles against the current scanner snapshot.
/// A missing or ambiguous required role prevents construction.
@MainActor
public final class FacilityResolver {
	private let available: [FacilityEntry]
	private(set) var dependencies: [FacilityEntry] = []
	private(set) var complete = true

	init(_ available: [FacilityEntry]) {
		self.available = available
	}

	public func require<F: Facility>(
		_ type: F.Type,
		device: UUID,
		facility: UUID? = nil
	) -> F? {
		let matches = available.filter {
			!$0.isRemoved && $0.id.device == device &&
			(facility == nil || $0.id.facility == facility) && $0.facility is F
		}
		guard matches.count == 1, let entry = matches.first, let resolved = entry.facility as? F else {
			complete = false
			return nil
		}
		if !dependencies.contains(where: { $0 === entry }) { dependencies.append(entry) }
		return resolved
	}
}
