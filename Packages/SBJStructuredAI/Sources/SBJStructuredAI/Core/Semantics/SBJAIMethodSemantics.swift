import Foundation
import SBJStructure
import SBJLocalization

/// The requested effect, independent of the Swift receiver's mutating keyword.
public enum SBJAIMethodIntent: String, Codable, Sendable, CaseIterable {
    case calculate, preview, propose, command
}

/// Host policy for a canonical method and intent. The closure must be side-effect-free.
/// Command intent authorizes proposal only; actual dispatch requires a separate host handler and explicit review.
public typealias SBJAIMethodAuthorization = @MainActor (SBJStructuralSemanticMethod, SBJAIMethodIntent) -> Bool

/// Typed signature information supplied to model-independent interpretation strategies.
public struct SBJAIMethodSignature: Codable, Sendable, Equatable {
    public struct Parameter: Codable, Sendable, Equatable {
        public let name: String
        public let title: String
        public let type: String
        public let aliases: [String]
        public let summary: String?
        public let details: String?
    }
    public let title: String
    public let parameters: [Parameter]
    public let returnType: String
    public let mutating: Bool
    /// Structurally compatible requests, not host authorization to execute.
    public let intents: [SBJAIMethodIntent]
}

enum SBJAIMethodSemantics {
    static func signature(_ method: SBJStructuralSemanticMethod, intents: [SBJAIMethodIntent]) -> SBJAIMethodSignature {
        let definition = method.definition
        return .init(title: definition.displayName, parameters: definition.parameters.map {
            .init(name: $0.name, title: $0.displayName, type: String(describing: $0.valueType), aliases: $0.aliases,
                summary: $0.nomenclature?.summary, details: $0.nomenclature?.details)
        }, returnType: String(describing: definition.returnType), mutating: definition.isMutating, intents: intents)
    }
    static func description(_ method: SBJStructuralSemanticMethod) -> SBJSemanticValue {
        func nomenclature(_ info: SBJNomenclature) -> SBJSemanticValue {
            .object(["title": .text(info.title), "summary": info.summary.map(SBJSemanticValue.text) ?? .null,
                "details": info.details.map(SBJSemanticValue.text) ?? .null,
                "aliases": .array(info.aliases.map(SBJSemanticValue.text)),
                "children": .object(info.children.mapValues(nomenclature))])
        }
        let definition = method.definition
        return .object(["title": .text(definition.displayName), "kind": .text("method"),
            "nomenclature": nomenclature(definition.nomenclature),
            "parameters": .array(definition.parameters.map { parameter in
                .object(["name": .text(parameter.name), "label": parameter.label.map(SBJSemanticValue.text) ?? .null,
                    "type": .text(String(describing: parameter.valueType)), "title": .text(parameter.displayName),
                    "nomenclature": parameter.nomenclature.map(nomenclature) ?? .null])
            }), "returnType": .text(String(describing: definition.returnType)), "mutating": .bool(definition.isMutating), "effect": .text(String(describing: definition.effect))])
    }
    /// Resolve collection identities through the same snapshot resolver as reads.
    static func memberLocations(_ method: SBJStructuralSemanticMethod, declarationPath: [String],
                                resolvedPath: [String], snapshot: SBJSemanticReadSnapshot) throws -> [[SBJStructuralSemanticStep]: String] {
        let slots = declarationPath.indices.filter { declarationPath[$0] == "*" }
        let canonicalSlots = method.ownerPath.indices.filter { method.ownerPath[$0] == .member }
        guard slots.count == canonicalSlots.count, resolvedPath.count == declarationPath.count else { throw SBJAIMethodExecution.Failure.invalidReceiver }
        var locations: [[SBJStructuralSemanticStep]: String] = [:]
        for (slot, canonical) in zip(slots, canonicalSlots) {
            let parent = Array(resolvedPath.prefix(slot))
            let parentLocation = parent.isEmpty ? [] : try snapshot.resolveCollection(parent)
            locations[Array(method.ownerPath.prefix(canonical + 1))] = try snapshot.resolveCollectionMember(parent, member: resolvedPath[slot], parent: parentLocation)
        }
        return locations
    }

    static func compatible(_ method: SBJStructuralSemanticMethod, intent: SBJAIMethodIntent, allowsMutation: Bool) -> Bool {
        guard method.definition.parameters.allSatisfy({ $0.valueType is any Decodable.Type }) else { return false }
        switch intent {
        case .command: return method.definition.effect == .externalCommand
        case .calculate: return method.definition.effect == .calculation && method.definition.returnsValue
        case .preview: return method.definition.effect == .documentMutation && method.isReceiverWritable
        case .propose: return allowsMutation && method.definition.effect == .documentMutation && method.isReceiverWritable
        }
    }
}

@MainActor
struct SBJAIMethodExecution {
    enum Failure: LocalizedError {
        case unauthorized, incompatible, invalidReceiver, excessiveResult, unsupportedResult, noVisibleChanges
        var errorDescription: String? {
            switch self {
            case .unauthorized: "The application has not authorized this method and execution mode."
            case .incompatible: "The method does not support the requested execution mode or arguments."
            case .invalidReceiver: "The method receiver cannot be resolved uniquely."
            case .excessiveResult: "The method result or proposed change is too large to present completely."
            case .unsupportedResult: "The method returned a value that cannot be presented structurally."
            case .noVisibleChanges: "The operation produced no visible structural changes."
            }
        }
    }
    struct Result {
        let evidence: String
        let proposed: Bool
    }
    typealias Executor = @MainActor ([String], SBJAIReasoningDecision, SBJAIMethodIntent) throws -> Result

    /// Resolve each member to the same canonical location used by the read resolver.
    /// Then use SBJStructure's checked receiver resolution and invocation.
    static func invoke<Root>(root: Root, snapshot: SBJSemanticReadSnapshot,
                             decision: SBJAIReasoningDecision, resolvedPath: [String], intent: SBJAIMethodIntent,
                             allowsMutation: Bool, authorization: SBJAIMethodAuthorization,
                             encoding: any SBJStructuralEncoding, isolation: SBJStructuralIsolation<Root>,
                             stage: (Root, [SBJFieldChangeSummary]) throws -> Void) throws -> Result {
        guard let method = snapshot.guidedSemanticIndex.method(for: decision.path) else { throw Failure.invalidReceiver }
        guard intent != .command, SBJAIMethodSemantics.compatible(method, intent: intent, allowsMutation: allowsMutation) else { throw Failure.incompatible }
        guard authorization(method, intent) else { throw Failure.unauthorized }
        guard decision.value.utf8.count <= 4096 else { throw Failure.excessiveResult }
        let arguments = try method.definition.decodeArguments(fromJSON: Data(decision.value.utf8))
        let locations = try SBJAIMethodSemantics.memberLocations(method, declarationPath: decision.path,
            resolvedPath: resolvedPath, snapshot: snapshot)
        try SBJAIGuidedDeadline.check()
        let invocation = try SBJAIIsolatedStructure.invoking(root, method: method, catalog: snapshot.semanticCatalog, arguments: arguments, isolation: isolation, options: snapshot.traversalOptions) { member in
            if member.declarationPath.last == .optionalMember { return true }
            return locations[member.declarationPath] == member.location
        }
        try SBJAIGuidedDeadline.check()
        var evidence = ""
        if method.definition.returnsValue {
            // Use the same structural value adapters as document reads, including
            // optional results. Do not serialize arbitrary unexposed state.
            let resultSnapshot = try SBJSemanticReadSnapshot(instance: invocation.value, traversalOptions: snapshot.traversalOptions)
            guard !resultSnapshot.hasUnreadableValue else { throw Failure.unsupportedResult }
            evidence = "method result: " + encoding.encodeValue(resultSnapshot.documentValue)
        }
        if method.definition.effect == .documentMutation {
            let changes = try SBJAIIsolatedStructure.summaries(invocation.differences, options: snapshot.traversalOptions, encoding: encoding)
            guard !changes.isEmpty else { throw Failure.noVisibleChanges }
            let changeText = changes.map { "\($0.field): \($0.oldValue) → \($0.proposedValue)" }.joined(separator: "\n")
            let prefix = intent == .preview ? "Projected changes (not applied):" : "Proposed changes (not applied):"
            evidence += (evidence.isEmpty ? "" : "\n") + prefix + "\n" + changeText
            guard evidence.utf8.count <= 4096 else { throw Failure.excessiveResult }
            if intent == .propose { try stage(invocation.receiver, changes) }
        }
        guard !evidence.isEmpty, evidence.utf8.count <= 4096 else { throw Failure.excessiveResult }
        return .init(evidence: evidence, proposed: intent == .propose)
    }

}
