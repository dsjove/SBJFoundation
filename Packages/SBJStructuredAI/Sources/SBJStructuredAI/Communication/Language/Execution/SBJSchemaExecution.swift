import SBJStructuredSemantics
import Foundation
import SBJStructure

/// Requested operands are DSL values, not the actual Swift operands consumed by
/// SBJStructuralValueOperation. The actor must validate and convert them first.
enum SBJValueTransformation: Sendable {
    case assign(SBJSchemaValue)
    case toggle
    case increase(SBJSchemaValue)
    case decrease(SBJSchemaValue)
    case multiply(SBJSchemaValue)
    case divide(SBJSchemaValue)
    case appendText(String)
    case prependText(String)
    case removeText(String)
    case replaceText(String, with: String)
    case advanceDate(TimeInterval)

    var kind: SBJValueOperationKind {
        switch self {
        case .assign: .assign
        case .toggle: .toggle
        case .increase: .increase
        case .decrease: .decrease
        case .multiply: .multiply
        case .divide: .divide
        case .appendText: .appendText
        case .prependText: .prependText
        case .removeText: .removeText
        case .replaceText: .replaceText
        case .advanceDate: .advanceDate
        }
    }
}

enum SBJCollectionElement: Sendable {
    case value(SBJSchemaValue)
    case declaredDefault
}

/// Mirrors the SBJStructure operation vocabulary without carrying Any operands.
enum SBJCollectionTransformation: Sendable {
    case append(SBJCollectionElement)
    case insert(SBJCollectionElement, at: Int)
    case remove(SBJMemberSelector)
    case replace(SBJMemberSelector, with: SBJSchemaValue)
    case move(SBJMemberSelector, to: Int)
    case duplicate(SBJMemberSelector)
    case clear
    case putKey(SBJSchemaValue, value: SBJSchemaValue)
    case insertKey(SBJSchemaValue, value: SBJSchemaValue)
    case replaceKey(SBJSchemaValue, value: SBJSchemaValue)
    case removeKey(SBJSchemaValue)
    case insertMember(SBJCollectionElement)
    case replaceMember(SBJMemberSelector, with: SBJSchemaValue)
    case removeMember(SBJMemberSelector)
    case setOptional(SBJCollectionElement)
    case clearOptional

    var kind: SBJCollectionOperationKind {
        switch self {
        case .append: .append
        case .insert: .insert
        case .remove: .remove
        case .replace: .replace
        case .move: .move
        case .duplicate: .duplicate
        case .clear: .clear
        case .putKey: .putKey
        case .insertKey: .insertKey
        case .replaceKey: .replaceKey
        case .removeKey: .removeKey
        case .insertMember: .insertMember
        case .replaceMember: .replaceMember
        case .removeMember: .removeMember
        case .setOptional: .setOptional
        case .clearOptional: .clearOptional
        }
    }
}

struct SBJMethodInvocation: Sendable {
    enum Intent: Sendable, Equatable { case calculate, preview, propose, command }
    let receiver: SBJInstanceAddress
    let method: SBJMethodIdentifier
    /// Ordered explicit arguments; source default expressions are not executable.
    let arguments: [SBJSchemaValue]
    let intent: Intent
}

indirect enum SBJExecutionRequest: Sendable {
    case transaction([SBJExecutionRequest])
    case value(SBJInstanceAddress, SBJValueTransformation)
    case collection(SBJInstanceAddress, SBJCollectionTransformation)
    case method(SBJMethodInvocation)
}

struct SBJCalculationEvidence: Sendable {
    let receiver: SBJInstanceAddress
    let method: SBJMethodIdentifier
    let value: SBJSchemaValue?
}

struct SBJSchemaChange: Sendable {
    /// Descriptive change evidence, never an executable address.
    let path: [String]
    let location: [String]
    let before: SBJSchemaValue?
    let after: SBJSchemaValue?
}

/// An actor-owned candidate identity, not an authorization or an execution.
struct SBJSchemaProposal: Sendable {
    let id: UUID
    let basedOn: SBJStructuralDocumentRevision
    let content: Content

    enum Content: Sendable {
        case document([SBJSchemaChange])
        case command(SBJSchemaCommandCandidate)
    }
}

/// The candidate preserves exact typed operands. The host command adapter
/// owns any later conversion to the public command transport contract.
struct SBJSchemaCommandCandidate: Sendable {
    let receiver: SBJInstanceAddress
    let method: SBJMethodIdentifier
    let arguments: [SBJSchemaValue]
    let destination: SBJAICommandDestination
}

enum SBJExecutionDisposition: Sendable {
    case committed(SBJStructuralDocumentRevision)
    case rejected
    case invalidated
    case dispatched
    case acknowledged(SBJAICommandAcknowledgment)
}

struct SBJSchemaExecutionReceipt: Sendable {
    let proposalID: UUID
    let disposition: SBJExecutionDisposition
    var changes: [SBJSchemaChange] = []
    var detailsOmitted = false
}

enum SBJExecutionResult: Sendable {
    case calculation(SBJCalculationEvidence)
    case preview(SBJCalculationEvidence, changes: [SBJSchemaChange])
    case proposal(SBJSchemaProposal)
    case receipt(SBJSchemaExecutionReceipt)
}
