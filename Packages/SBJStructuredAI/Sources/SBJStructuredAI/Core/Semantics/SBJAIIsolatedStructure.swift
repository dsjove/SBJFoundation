import Foundation
import SBJStructure

/// Bridges the assistant's unconstrained root to the typed structural operations.
enum SBJAIIsolatedStructure {
    enum Failure: LocalizedError {
        case unsupportedRoot, typeMismatch, unreadableDifference
        var errorDescription: String? {
            switch self {
            case .unsupportedRoot: "This document does not expose structural operations."
            case .typeMismatch: "The isolated document has an unexpected type."
            case .unreadableDifference: "A resulting change cannot be reviewed completely."
            }
        }
    }

    static func isolation<Root, Value>(for type: Value.Type, using contract: SBJStructuralIsolation<Root>) -> SBJStructuralIsolation<Value> {
        .init { value in
            guard let root = value as? Root, let copy = try contract.snapshot(of: root) as? Value else { throw Failure.typeMismatch }
            return copy
        }
    }

    static func replacing<Root>(_ root: Root, location: [String], replacement: Any,
                                isolation contract: SBJStructuralIsolation<Root>, options: SBJTraversalOptions) throws -> (Root, [SBJStructuralDifference]) {
        func apply<Value: SBJStructured>(_ value: Value) throws -> (Root, [SBJStructuralDifference]) {
            let result = try SBJStructuralMutation.replacingIsolated(value, at: location[...], with: replacement,
                isolation: isolation(for: Value.self, using: contract), options: options)
            guard let candidate = result.candidate as? Root else { throw Failure.typeMismatch }
            return (candidate, result.differences)
        }
        guard let value = root as? any SBJStructured else { throw Failure.unsupportedRoot }
        return try apply(value)
    }

    static func invoking<Root>(_ root: Root, method: SBJStructuralSemanticMethod, catalog: SBJStructuralSemanticCatalog,
                               arguments: [Any], isolation contract: SBJStructuralIsolation<Root>, options: SBJTraversalOptions,
                               matchingMember: (SBJStructuralSemanticMember) -> Bool) throws -> (receiver: Root, value: Any, differences: [SBJStructuralDifference]) {
        func apply<Value: SBJStructured>(_ value: Value) throws -> (Root, Any, [SBJStructuralDifference]) {
            let result = try catalog.invokingIsolated(method: method, in: value, arguments: arguments,
                isolation: isolation(for: Value.self, using: contract), options: options, matchingMember: matchingMember)
            guard let candidate = result.receiver as? Root else { throw Failure.typeMismatch }
            return (candidate, result.value, result.differences)
        }
        guard let value = root as? any SBJStructured else { throw Failure.unsupportedRoot }
        return try apply(value)
    }

    static func summaries(_ differences: [SBJStructuralDifference], options: SBJTraversalOptions,
                          encoding: any SBJStructuralEncoding) throws -> [SBJFieldChangeSummary] {
        var bytes = 0
        func render(_ occurrence: SBJStructuralValueOccurrence?) throws -> String {
            guard let occurrence else { return "(missing)" }
            let snapshot = try SBJSemanticReadSnapshot(instance: occurrence.value, traversalOptions: options)
            guard !snapshot.hasUnreadableValue else { throw Failure.unreadableDifference }
            return encoding.encodeValue(snapshot.documentValue)
        }
        return try differences.enumerated().map { index, difference in
            guard difference.kind != .indeterminate else { throw Failure.unreadableDifference }
            let occurrence = difference.after ?? difference.before
            let path = occurrence?.displayPath ?? []
            // Display names are not unique collection addresses. Preserve the
            // resolved member address alongside the human-readable field name.
            let members = (occurrence?.locationPath ?? []).compactMap { component -> String? in
                if component.hasPrefix("key:") { return component }
                if component.hasPrefix("index:"), let index = Int(component.dropFirst(6)) { return "item: \(index + 1)" }
                if component.hasPrefix("item:") { return component }
                return nil
            }
            let field = (path.isEmpty ? "Document" : path.joined(separator: " / ")) +
                (members.isEmpty ? "" : " [" + members.joined(separator: " / ") + "]")
            let summary = SBJFieldChangeSummary(field: field,
                oldValue: try render(difference.before), proposedValue: try render(difference.after))
            bytes += summary.field.utf8.count + summary.oldValue.utf8.count + summary.proposedValue.utf8.count + 10
            guard index < 64, bytes <= 3500 else { throw SBJAIMethodExecution.Failure.excessiveResult }
            return summary
        }
    }
}
