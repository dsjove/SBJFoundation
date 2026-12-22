import Foundation
import IoTByJove
import SBJLocalization

/// A detached review token. Any newer request, even another zero, supersedes it.
public struct CircuitCubeReview: Equatable, Sendable {
	public let sessionID: UUID
	public let requests: [UInt64]
	public let name: String
	public let settings: [String]
	public let battery: String
}

public extension CircuitCubeSession {
	var review: CircuitCubeReview? {
		guard available else { return nil }
		let batteryText: String
		switch battery.state {
		case .unknown: batteryText = "Unknown"
		case .reading: batteryText = "Reading"
		case .unavailable: batteryText = "Unavailable"
		case .voltage(let value): batteryText = "\(value) V"
		}
		return CircuitCubeReview(
			sessionID: sessionID,
			requests: outputs.map(\.requestRevision),
			name: cube.names.displayName,
			settings: outputs.map { output in
				let applied = output.role.calibrated(output.control) ?? 0
				return "\(output.nomenclature.title): requested \(output.control)%, calibrated \(applied)%"
			},
			battery: batteryText
		)
	}

	/// True means the normal stop path was invoked. No physical result is inferred.
	@discardableResult
	func requestStop(matching expected: CircuitCubeReview) -> Bool {
		guard !outputs.isEmpty, review == expected else { return false }
		fullStop()
		return true
	}
}
