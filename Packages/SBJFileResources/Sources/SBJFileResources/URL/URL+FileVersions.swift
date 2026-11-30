#if !os(watchOS)
import Foundation

public extension URL {
	/// Resolves conflicts by keeping this version or replacing it with the newest conflicting version.
	/// The caller selects the policy. All other versions are removed after resolution.
	func sbjResolveFileVersions(keepingCurrent: Bool) throws {
		var coordinationError: NSError?
		var operationError: Error?
		NSFileCoordinator().coordinate(
			writingItemAt: self,
			options: [],
			error: &coordinationError
		) { coordinatedURL in
			do {
				let versions = NSFileVersion.unresolvedConflictVersionsOfItem(at: coordinatedURL) ?? []
				if !keepingCurrent, let external = versions.max(by: {
					($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast)
				}) {
					_ = try external.replaceItem(at: coordinatedURL)
				}
				for version in versions { version.isResolved = true }
				try NSFileVersion.removeOtherVersionsOfItem(at: coordinatedURL)
			} catch {
				operationError = error
			}
		}
		if let coordinationError { throw coordinationError }
		if let operationError { throw operationError }
	}
}
#endif
