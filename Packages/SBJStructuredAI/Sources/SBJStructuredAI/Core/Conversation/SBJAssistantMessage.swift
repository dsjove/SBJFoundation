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

	public init(id: UUID = UUID(), speaker: Speaker, text: String, evidence: String? = nil) {
		self.id = id
		self.speaker = speaker
		self.text = text
		self.evidence = evidence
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
