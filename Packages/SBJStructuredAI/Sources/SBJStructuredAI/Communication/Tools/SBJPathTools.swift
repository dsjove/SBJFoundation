import Foundation
import SBJStructuredSemantics

enum SBJPathTool: String, CaseIterable, Sendable {
	static let revision = 15
	case resolve, describe, read, write, transform

	var capability: SBJAIInstructions.Capabilities {
		switch self {
		case .resolve, .describe: .staticDiscovery
		case .read: .runtimeReads
		default: .mutations
		}
	}
	static func available(capabilities: SBJAIInstructions.Capabilities) -> [Self] {
		allCases.filter { capabilities.contains($0.capability) }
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
		case .describe: "Discover meaning and immediate semantic members at an exact path, including existing collection names, without reading member contents."
		case .read: "Return the current value at an exact path."
		case .write: "Assign a value at a resolved key path."
		case .transform: "Propose an atomic sequence of transformations."
		}
	}
	// The native adapter owns its GenerationSchema; only one operation
	// contract exists. Verify that the typed request matches the registered tool.
	var definition: SBJAIToolDefinition { .init(name: rawValue, description: explanation) }

	func validate(_ request: SBJPathRequest) throws {
		switch (self, request) {
		case (.resolve, .resolve), (.describe, .describe), (.read, .read), (.write, .write): break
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
