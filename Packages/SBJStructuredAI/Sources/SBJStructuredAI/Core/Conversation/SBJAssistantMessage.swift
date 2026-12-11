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
	/// Host-retrieved evidence, independent of the conversational answer.
	public let evidence: String?
	/// Host-owned result of an executed operation, visible independently of diagnostics.
	/// Present before generated explanation. Not a mutation receipt.
	public let executionResult: String?

	public init(id: UUID = UUID(), speaker: Speaker, text: String, evidence: String? = nil, executionResult: String? = nil) {
		self.id = id
		self.speaker = speaker
		self.text = text
		self.evidence = evidence
		self.executionResult = executionResult
	}
}

/// Each message kind owns its presentation nomenclature, as in other SBJFoundation models.
public extension SBJAssistantMessage.Speaker {
	var nomenclature: SBJNomenclature {
		switch self {
		case .user: SBJAssistantNomenclature.speakerUser
		case .assistant: SBJAssistantNomenclature.speakerAssistant
		case .error: SBJAssistantNomenclature.speakerError
		case .diagnostic: SBJAssistantNomenclature.speakerDiagnostic
		}
	}
}
