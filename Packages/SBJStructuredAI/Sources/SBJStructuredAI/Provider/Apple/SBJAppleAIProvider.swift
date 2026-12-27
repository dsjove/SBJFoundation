#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleAIProvider: SBJAIProvider {
	private let model: any LanguageModel
	private let fallback: @MainActor () -> SBJAIAvailability

	init(model: any LanguageModel, fallback: @escaping @MainActor () -> SBJAIAvailability) {
		self.model = model
		self.fallback = fallback
	}

	var availability: SBJAIAvailability {
		if let system = model as? SystemLanguageModel {
			switch system.availability {
			case .available: return .ready
			case .unavailable(let reason):
				switch reason {
				case .deviceNotEligible: return .unsupported
				case .appleIntelligenceNotEnabled: return .disabled
				case .modelNotReady: return .unavailable
				@unknown default: return .unavailable
				}
			@unknown default: return .unavailable
			}
		}
		if let cloud = model as? PrivateCloudComputeLanguageModel {
			switch cloud.availability {
			case .available: return .ready
			case .unavailable(.deviceNotEligible): return .unsupported
			case .unavailable(.systemNotReady): return .unavailable
			default:
				let system = SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
				return system.availability == .disabled ? .disabled : .unavailable
			}
		}
		return fallback()
	}

	func prepare() async throws { try Task.checkCancellation() }
	func contextCapacity() async throws -> Int? { try await model.measuredContextCapacity() }
	func tokenCount(for content: String) async throws -> Int? { try await model.measuredTokens(for: content) }

	var supportsStructuralTools: Bool { true }


	func makeSession(configuration: SBJAIProviderSessionConfiguration) async throws -> any SBJAIProviderSession {
		try Task.checkCancellation()
		let tools = try SBJNativeTools(definitions: configuration.tools)
		// Register the same typed tools measured during preflight. The OS 27
		// profile supplies native instructions and generation settings; Apple
		// controls invocation and continuation within the session.
		let profile = SBJAppleSessionProfile(
			model: model,
			instructions: .init(instructions: configuration.instructions, tools: tools),
			maximumResponseTokens: configuration.maximumResponseTokens
		)
		let native = LanguageModelSession(profile: profile)
		return SBJAppleAIProviderSession(
			native: native,
			model: model,
			streamsResponses: configuration.streamsResponses
		)
	}

	func sessionTokenCount(for configuration: SBJAIProviderSessionConfiguration,
						   observe: @MainActor (SBJAIRegistrationObservation) -> Void) async throws -> Int? {
		let nativeTools: [any Tool]
		do { nativeTools = try SBJNativeTools(definitions: configuration.tools) }
		catch {
			observe(.measurementFailure(name: "native tool schema construction", reason: String(reflecting: error)))
			throw error
		}
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys]
		observe(.preparedPayload("Prepared Apple native registration (not a created session): " +
			(nativeTools.isEmpty ? "no native tools" : nativeTools.map { $0.name }.joined(separator: ", "))))
		for tool in nativeTools {
			let schema = tool.parameters
			let parameters: String
			do { parameters = String(decoding: try encoder.encode(schema), as: UTF8.self) }
			catch {
				observe(.measurementFailure(name: "native tool \(tool.name) schema diagnostic encoding", reason: String(reflecting: error)))
				parameters = schema.debugDescription
			}
			observe(.preparedContent(name: "Apple native tool \(tool.name) description", text: tool.description))
			observe(.preparedContent(name: "Apple native tool \(tool.name) parameters", text: parameters))
		}
		observe(.resourceMeasurement(name: "nativeToolCount", value: nativeTools.count))

		func measure(_ name: String, operation: @MainActor () async throws -> Int?) async throws -> Int? {
			do {
				let count = try await operation().flatMap { $0 >= 0 ? $0 : nil }
				try Task.checkCancellation()
				observe(.resourceMeasurement(name: name, value: count))
				return count
			} catch {
				try Task.checkCancellation()
				if error is CancellationError { throw error }
				observe(.resourceMeasurement(name: name, value: nil))
				observe(.measurementFailure(name: name, reason: String(reflecting: error)))
				return nil
			}
		}
		func sum(_ first: Int?, _ second: Int?) -> Int? {
			guard let first, let second, first <= Int.max - second else { return nil }
			return first + second
		}
		let instructions = try await measure("nativeInstructionTokens") {
			try await model.measuredTokens(for: Instructions { configuration.instructions })
		}
		let tools = try await measure("nativeToolRegistrationTokens") {
			if nativeTools.isEmpty { return 0 }
			return try await model.measuredTokens(for: nativeTools)
		}
		// Measure the actual combined instructions/tool definitions as one native
		// transcript when supported, rather than pretending independent counts add exactly.
		func registrationTranscriptTokens(for tools: [any Tool]) async throws -> Int? {
			guard let system = model as? SystemLanguageModel else { return nil }
			let definitions = tools.map { tool in
				Transcript.ToolDefinition(name: tool.name, description: tool.description, parameters: tool.parameters)
			}
			let initial = Transcript(entries: [.instructions(.init(segments: [.text(.init(content: configuration.instructions))], toolDefinitions: definitions))])
			let count: Int = try await system.tokenCount(for: initial)
			return count
		}
		let transcript = try await measure("nativeRegistrationTranscriptTokens") {
			try await registrationTranscriptTokens(for: nativeTools)
		}
		let registration = transcript ?? sum(instructions, tools)
		observe(.preparedPayload("Registration token budget source: \(transcript != nil ? "native instruction/tool transcript" : "sum of independently measured instructions and tools (estimate)")" + "."))
		return registration
	}
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJLanguageModel {
	@MainActor
	func makeAppleProvider() -> (any SBJAIProvider)? {
		switch self {
		case .system:
			return SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
		case .privateCloudCompute:
			return SBJAppleAIProvider(model: PrivateCloudComputeLanguageModel(), fallback: { .unavailable })
		case .injected(let native):
			guard let model = native.instance as? any LanguageModel else { return nil }
			return SBJAppleAIProvider(model: model, fallback: native.availability)
		case .provider(let provider): return provider
		case .none: return nil
		}
	}
}
#endif
