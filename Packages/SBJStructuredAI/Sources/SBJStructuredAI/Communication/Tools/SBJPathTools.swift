import Foundation
import SBJStructuredSemantics

enum SBJPathTool: String, CaseIterable, Sendable {
	static let revision = 20
	case resolve, describe, read, write, transform, invoke

	var capability: SBJAIInstructions.Capabilities {
		switch self {
		case .resolve, .describe: .staticDiscovery
		case .read: .runtimeReads
		case .invoke: .commands
		case .write, .transform: .mutations
		}
	}
	static func available(capabilities: SBJAIInstructions.Capabilities, prospective: Bool = false) -> [Self] {
		allCases.filter { tool in
			guard capabilities.contains(tool.capability) else { return false }
			if prospective && tool == .transform { return false }
			// Transform also supports one assignment. Keep a five-tool inventory
			// when structural mutation and command authority are both connected.
			if !prospective && capabilities.contains(.commands) && tool == .write { return false }
			return true
		}
	}
	/// Model-facing purpose, used by native registration.
	/// Apple recommends short action-oriented names and descriptions without
	/// implementation details (WWDC25 session 301, tool calling).
	/// Evaluate clearer verb-object names as a contract change across providers,
	/// not an Apple-only alias; retain capability gating and exact dispatch.
	/// https://developer.apple.com/videos/play/wwdc2025/301/
	var explanation: String {
		switch self {
		case .resolve: "Find application addresses matching supplied semantic keys."
		case .describe: "Discover meaning and immediate member names and addresses at one exact path."
		case .read: "Read current values and summaries at one exact path."
		case .write: "Assign one scalar or supported atomic value at an exact path."
		case .transform: "Apply one or more ordered assignments and ownership edits as one transaction."
		case .invoke: "Invoke a declared external command on an exact receiver."
		}
	}
	// The native adapter owns its GenerationSchema; only one operation
	// contract exists. Verify that the typed request matches the registered tool.
	var definition: SBJAIToolDefinition { .init(name: rawValue, description: explanation) }

	func validate(_ request: SBJPathRequest) throws {
		switch (self, request) {
		case (.resolve, .resolve), (.describe, .describe), (.read, .read), (.write, .write): break
		case (.invoke, .invoke(_, let method, let arguments)):
			guard !method.isEmpty, arguments.count <= 32 else { throw SBJAIError.unsupportedModelInput }
		case (.transform, .transform(let operations)):
			guard !operations.isEmpty, operations.count <= 64 else { throw SBJAIError.unsupportedModelInput }
		default: throw SBJAIError.unsupportedModelInput
		}
		for path in request.exactPaths {
			for component in path.components {
				if case .ordinal(let n) = component, n <= 0 { throw SBJAIError.unsupportedModelInput }
			}
		}
	}
}
