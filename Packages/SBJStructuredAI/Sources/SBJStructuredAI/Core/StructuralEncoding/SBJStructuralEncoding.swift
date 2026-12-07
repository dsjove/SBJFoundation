import Foundation

/// Model-independent encoding of the declared shape and live semantic data.
/// Strategies are immutable, Sendable and may be selected independently of a model.
public protocol SBJStructuralEncoding: Sendable {
    var name: String { get }
    var schemaInstructions: String { get }
    var keyPathInstructions: String { get }
    var readInstructions: String { get }
    var documentInstructions: String { get }
    var structureHeading: String { get }
    var includeDocumentInInstructions: Bool { get }
    func encodeKeyPaths(_ snapshot: SBJSemanticReadSnapshot) -> String
    func encodeDocument(_ snapshot: SBJSemanticReadSnapshot) -> String
    func encodeValue(_ value: SBJSemanticValue) -> String
    func encodeReadResult(_ result: SBJSemanticReadResult) -> String
}

public extension SBJStructuralEncoding {
    var includeDocumentInInstructions: Bool { false }
    var readInstructions: String { "" }
    /// Convenience for inspecting package instructions; session policy is not a strategy requirement.
    var instructions: [String] {
        SBJSessionInstructions(domain: "", documentName: "document", encoding: self, allowsMutation: false).sections
    }
    func baseInstructions(domain: String, documentName: String = "document", allowsMutation: Bool = false) -> String {
        SBJSessionInstructions(domain: domain, documentName: documentName, encoding: self, allowsMutation: allowsMutation).base
    }
    func completeInstructions(domain: String, documentName: String = "document", snapshot: SBJSemanticReadSnapshot, allowsMutation: Bool = false) -> String {
        SBJSessionInstructions(domain: domain, documentName: documentName, encoding: self, allowsMutation: allowsMutation).complete(snapshot: snapshot)
    }
    func encodeDocument(_ snapshot: SBJSemanticReadSnapshot) -> String { encodeValue(snapshot.documentValue) }
    func encodeReadResult(_ result: SBJSemanticReadResult) -> String {
        result.renderPrompt(valueEncoder: encodeValue)
    }
}
