import Foundation
import IoTByJove
import IoTVendors
import SBJLocalization
import SBJStructure

/// A logical control may drive several ports in a single vendor command.
@SBJStructure
public struct CircuitCubeOutput: Sendable {
	public let key: String
	public let title: String
	public let role: PowerRole
	public let ports: [CircuitCube.Port]
	public let inverted: Set<CircuitCube.Port>

	public init(
		_ key: String,
		title: String,
		role: PowerRole,
		ports: [CircuitCube.Port],
		inverted: Set<CircuitCube.Port> = []
	) {
		self.key = key
		self.title = title
		self.role = role
		self.ports = ports
		self.inverted = inverted
	}

	func command(_ calibratedPercent: Double) -> [CircuitCube.Port: Int16] {
		let power = Int16(calibratedPercent * 255 / 100)
		var result: [CircuitCube.Port: Int16] = [:]
		for port in ports {
			result[port] = inverted.contains(port) ? -power : power
		}
		return result
	}

	@MainActor
	@SBJExclude var nomenclature: SBJNomenclature {
		let labels = ports.map { $0.abbreviation }.joined(separator: " + ")
		// The application declares the logical output name. Physical ports are
		// wiring information, not part of the output's semantic identity.
		let mapping = ports.count == 1 ? "Controls port \(labels)." : "Controls ports \(labels)."
		let summary: String
		switch role {
		case .motor:
			summary = mapping
		case .lighting:
			summary = ports.count > 1 ? "\(mapping) Lights change together." : mapping
		}
		return .init(title: title, summary: summary)
	}
}

@SBJStructure
public struct CircuitCubeWiring: Sendable {
	public enum Invalid: Error, Equatable {
		case key
		case ports
		case inversion
		case calibration
	}

	public let outputs: [CircuitCubeOutput]

	public init(_ outputs: [CircuitCubeOutput]) throws {
		var ports: Set<CircuitCube.Port> = []
		var keys: Set<String> = []
		for output in outputs {
			guard !output.key.isEmpty, keys.insert(output.key).inserted else { throw Invalid.key }
			guard !output.ports.isEmpty else { throw Invalid.ports }
			for port in output.ports {
				guard ports.insert(port).inserted else { throw Invalid.ports }
			}
			guard output.inverted.isSubset(of: Set(output.ports)),
				output.inverted.isEmpty || output.role != .lighting else { throw Invalid.inversion }
			guard output.role.calibrated(0) != nil else { throw Invalid.calibration }
		}
		self.outputs = outputs
	}
}
