import Foundation
import SBJStructure
import SBJLocalization

/// The requested effect, independent of the Swift receiver's mutating keyword.
public enum SBJAIMethodIntent: String, Codable, Sendable, CaseIterable {
    case calculate, preview, propose
}

/// The host explicitly authorizes side-effect-safe execution for a semantic method.
/// Authorization does not replace the document revision, editing or approval checks.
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
            }), "returnType": .text(String(describing: definition.returnType)), "mutating": .bool(definition.isMutating)])
    }
    static func compatible(_ method: SBJStructuralSemanticMethod, intent: SBJAIMethodIntent, allowsMutation: Bool) -> Bool {
        guard method.definition.parameters.allSatisfy({ $0.valueType is any Decodable.Type }) else { return false }
        switch intent {
        case .calculate: return !method.definition.isMutating && method.definition.returnsValue
        case .preview: return method.definition.isMutating && method.isReceiverWritable
        case .propose: return allowsMutation && method.definition.isMutating && method.isReceiverWritable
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
                             encoding: any SBJStructuralEncoding,
                             stage: (Root, [SBJFieldChangeSummary]) throws -> Void) throws -> Result {
        guard let method = snapshot.guidedSemanticIndex.method(for: decision.path) else { throw Failure.invalidReceiver }
        guard SBJAIMethodSemantics.compatible(method, intent: intent, allowsMutation: allowsMutation) else { throw Failure.incompatible }
        guard authorization(method, intent) else { throw Failure.unauthorized }
        if method.definition.isMutating, Swift.type(of: root) is AnyClass { throw Failure.incompatible }
        guard decision.value.utf8.count <= 4096 else { throw Failure.excessiveResult }
        let arguments = try method.definition.decodeArguments(fromJSON: Data(decision.value.utf8))
        let slots = decision.path.indices.filter { decision.path[$0] == "*" }
        let canonicalSlots = method.ownerPath.indices.filter { method.ownerPath[$0] == .member }
        guard slots.count == canonicalSlots.count, resolvedPath.count == decision.path.count else { throw Failure.invalidReceiver }
        var locations: [[SBJStructuralSemanticStep]: String] = [:]
        for (slot, canonical) in zip(slots, canonicalSlots) {
            let parent = Array(resolvedPath.prefix(slot))
            let parentLocation = parent.isEmpty ? [] : try snapshot.resolveCollection(parent)
            locations[Array(method.ownerPath.prefix(canonical + 1))] = try snapshot.resolveCollectionMember(parent, member: resolvedPath[slot], parent: parentLocation)
        }
        try SBJAIGuidedDeadline.check()
        let invocation = try snapshot.semanticCatalog.invoking(method: method, in: root, arguments: arguments) { member in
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
        if method.definition.isMutating {
            let candidate = try SBJSemanticReadSnapshot(instance: invocation.receiver, traversalOptions: snapshot.traversalOptions)
            let changes = try differences(before: snapshot.documentValue, after: candidate.documentValue, encoding: encoding)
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

    /// Compare the semantic document projection; never silently truncate a review.
    /// The authorizing host must ensure the operation affects only reviewable state.
    static func differences(before: SBJSemanticValue, after: SBJSemanticValue,
                            encoding: any SBJStructuralEncoding) throws -> [SBJFieldChangeSummary] {
        var changes: [SBJFieldChangeSummary] = []
        var bytes = 0
        func walk(_ lhs: SBJSemanticValue?, _ rhs: SBJSemanticValue?, path: [String]) throws {
            guard lhs != rhs else { return }
            if case .object(let left)? = lhs, case .object(let right)? = rhs {
                for key in Set(left.keys).union(right.keys).sorted() {
                    try walk(left[key], right[key], path: path + [key])
                }
            } else if case .array(let left)? = lhs, case .array(let right)? = rhs, left.count == right.count {
                for index in left.indices { try walk(left[index], right[index], path: path + ["@\(index + 1)"]) }
            } else {
                let change = SBJFieldChangeSummary(field: path.isEmpty ? "Document" : path.joined(separator: " / "),
                    oldValue: lhs.map(encoding.encodeValue) ?? "(missing)", proposedValue: rhs.map(encoding.encodeValue) ?? "(missing)")
                bytes += change.field.utf8.count + change.oldValue.utf8.count + change.proposedValue.utf8.count + 10
                guard changes.count < 64, bytes <= 3500 else { throw Failure.excessiveResult }
                changes.append(change)
            }
        }
        try walk(before, after, path: [])
        return changes
    }
}
