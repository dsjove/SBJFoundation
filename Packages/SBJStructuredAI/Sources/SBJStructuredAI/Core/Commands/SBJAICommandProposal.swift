import Foundation
import SBJStructure

/// Resolve a declared external operation against the isolated document snapshot.
/// This path only reads metadata, validates arguments and resolves the receiver;
/// it never invokes the structural method or creates a replacement document.
@MainActor
enum SBJAICommandProposal {
    static func prepare<Root>(root: Root, snapshot: SBJSemanticReadSnapshot,
                              method: SBJStructuralSemanticMethod, decision: SBJAIReasoningDecision,
                              resolvedPath: [String], documentID: String, revision: Int, id: UUID) throws -> SBJAICommandSelection {
        guard decision.action == .proposeCommand,
              SBJAIMethodSemantics.compatible(method, intent: .command, allowsMutation: false),
              decision.value.utf8.count <= 4096 else { throw SBJAICommandExecution.Failure.invalidRequest }
        let arguments = Data(decision.value.utf8)
        _ = try method.definition.decodeArguments(fromJSON: arguments)
        let locations = try SBJAIMethodSemantics.memberLocations(method, declarationPath: decision.path,
            resolvedPath: resolvedPath, snapshot: snapshot)
        let resolution = snapshot.semanticCatalog.resolve(in: root, path: method.ownerPath, limit: 2) { member in
            if member.declarationPath.last == .optionalMember { return true }
            return locations[member.declarationPath] == member.location
        }
        guard !resolution.truncated, resolution.occurrences.count == 1,
              let receiver = resolution.occurrences.first,
              ObjectIdentifier(type(of: receiver.value)) == ObjectIdentifier(method.ownerType) else {
            throw SBJAIMethodExecution.Failure.invalidReceiver
        }
        return .init(id: id, documentID: documentID, revision: revision, declarationPath: decision.path,
            resolvedPath: resolvedPath, receiverIdentityPath: receiver.identityPath,
            receiverIsPositional: receiver.isPositional, parameterNames: method.definition.parameters.map(\.displayName), arguments: arguments)
    }
}
