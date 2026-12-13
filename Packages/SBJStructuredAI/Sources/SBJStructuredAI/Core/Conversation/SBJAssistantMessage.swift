import Foundation
import SBJLocalization

/// A display-only conversation message. The reusable coordinator owns message
/// retention; this value does not carry a document model reference.
public struct SBJAssistantMessage: Identifiable, Equatable, Sendable {
	public enum Speaker: Sendable, Equatable {
		case user
		case assistant
		case error
		case diagnostic
	}

	public let id: UUID
	public let speaker: Speaker
	public let text: String
	/// Resolved document path, displayed separately and never spoken.
	public let keyPath: [String]?
	/// Host-retrieved evidence, independent of the conversational answer.
	public let evidence: String?
	/// Host-owned result of an executed operation, visible independently of diagnostics.
	/// Present before generated explanation. Not a mutation receipt.
	public let executionResult: String?

	public init(id: UUID = UUID(), speaker: Speaker, text: String, evidence: String? = nil, executionResult: String? = nil, keyPath: [String]? = nil) {
		self.id = id
		self.speaker = speaker
		self.text = text
		self.keyPath = keyPath
		self.evidence = evidence
		self.executionResult = executionResult
	}
}

/// Each message kind owns its presentation nomenclature, as in other SBJFoundation models.
public extension SBJAssistantMessage.Speaker {
	var nomenclature: SBJNomenclature { nomenclature(in: .init()) }

	func nomenclature(in vocabulary: SBJAssistantVocabulary) -> SBJNomenclature {
		switch self {
		case .user: vocabulary.speakerUser
		case .assistant: vocabulary.speakerAssistant
		case .error: vocabulary.speakerError
		case .diagnostic: vocabulary.speakerDiagnostic
		}
	}
}
