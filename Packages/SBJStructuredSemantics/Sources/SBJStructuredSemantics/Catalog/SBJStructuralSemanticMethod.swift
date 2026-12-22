import SBJStructure
import SBJLocalization

/// A method on a declaration owner. A method identifier plus its owner's
/// canonical declaration path distinguishes overloads and repeated nested types.
/// Collection identities belong to runtime resolution, never to these paths.
public struct SBJStructuralSemanticMethod: Sendable {
    public let ownerPath: [SBJStructuralSemanticStep]
    public let ownerType: Any.Type
    public let definition: SBJMethodDefinition
    /// Structural permission to replace this owner after a mutating call.
    /// Neither this nor discovery grants authority to execute a method.
    public let isReceiverWritable: Bool
    public let vocabulary: [String]

    static func collect(from declarations: [SBJStructuralSemanticDeclaration], options: SBJTraversalOptions) -> [Self] {
        var definitionsByType: [ObjectIdentifier: [SBJMethodDefinition]] = [:]
        var result: [Self] = []
        for owner in declarations {
            guard let type = owner.declaredType as? any SBJMethodProviding.Type else { continue }
            let key = ObjectIdentifier(type)
            let definitions: [SBJMethodDefinition]
            if let cached = definitionsByType[key] { definitions = cached }
            else {
                definitions = methodDefinitions(of: type).filter { options.includesMethodVisibility($0.visibility) }
                definitionsByType[key] = definitions
            }
            for method in definitions {
                let methodTerms: [String] = [method.sourceName, method.displayName, method.nomenclature.summary ?? "", method.nomenclature.details ?? ""] + method.aliases
                let parameterTerms: [String] = method.parameters.flatMap { parameter -> [String] in
                    let terms: [String] = [parameter.name, parameter.label ?? "", parameter.displayName, parameter.nomenclature?.summary ?? "", parameter.nomenclature?.details ?? ""]
                    return terms + parameter.aliases
                }
                var seen = Set<String>()
                result.append(.init(ownerPath: owner.path, ownerType: owner.declaredType, definition: method,
                    isReceiverWritable: owner.isWritable,
                    vocabulary: (owner.vocabulary + methodTerms + parameterTerms).filter { !$0.isEmpty && seen.insert($0).inserted }))
            }
        }
        return result
    }
}

private func methodDefinitions<Root: SBJMethodProviding>(of type: Root.Type) -> [SBJMethodDefinition] {
    type.sbjMethods.map(\.definition)
}

private extension SBJTraversalOptions {
    func includesMethodVisibility(_ visibility: SBJPropertyVisibility) -> Bool {
        switch visibility {
        case .publicAccess: contains(.publicAccess)
        case .packageAccess: contains(.packageAccess)
        case .internalAccess: contains(.internalAccess)
        }
    }
}

/// A detached method result and its actual discoverable consequences.
public struct SBJStructuralMethodResult<Root> {
    public let receiver: Root
    public let value: Any
    public let differences: [SBJStructuralDifference]
}

public extension SBJStructuralSemanticCatalog {
    /// Finds methods on the exact canonical owner path (including explicit
    /// optional layers). Methods do not alter the property catalog's ordinals.
    func methods(at ownerPath: [SBJStructuralSemanticStep]) -> [SBJStructuralSemanticMethod] {
        methods.filter { $0.ownerPath == ownerPath }
    }

    /// Resolves the receiver against the supplied *current* value before invoking
    /// a method, and returns a replacement root for a mutating call. A caller
    /// supplies any necessary runtime member identity predicate and verifies
    /// document revisions, permissions and side-effect policy beforehand.
    /// This API does not persist data or automatically grant preview safety.
    func invoking<Root>(method: SBJStructuralSemanticMethod, in root: Root, arguments: [Any],
                        matchingMember: (SBJStructuralSemanticMember) -> Bool = { _ in true }) throws -> SBJMethodInvocationResult<Root> {
        let canonical = try canonicalMethod(method)
        return try invoke(canonical, in: root, arguments: arguments, matchingMember: matchingMember, requiredEffect: nil)
    }

    /// Resolve and invoke a declared local method on detached root state.
    /// Reject external and unclassified methods before dispatch. The caller
    /// still owns authorization, current revision checks, and eventual persistence.
    /// The member predicate, arguments and result must respect the same isolation contract.
    func invokingIsolated<Root: SBJStructured>(
        method: SBJStructuralSemanticMethod, in root: Root, arguments: [Any],
        isolation: SBJStructuralIsolation<Root>, options: SBJTraversalOptions,
        matchingMember: (SBJStructuralSemanticMember) -> Bool
    ) throws -> SBJStructuralMethodResult<Root> {
        let canonical = try canonicalMethod(method)
        let effect = canonical.definition.effect
        guard effect.isStageable else { throw SBJStructuralExecutionError.methodNotStageable }
        let before = try isolation.snapshot(of: root)
        let detached = try isolation.snapshot(of: root)
        let invocation = try invoke(canonical, in: detached, arguments: arguments,
                                    matchingMember: matchingMember, requiredEffect: effect)
        let candidate = try isolation.snapshot(of: invocation.receiver)
        try candidate.invariant(at: .root)
        if effect == .calculation && !SBJStructuralCompare.equals(before, candidate) {
            throw SBJStructuralExecutionError.calculationChangedReceiver
        }
        return .init(receiver: candidate, value: invocation.value,
                     differences: SBJStructuralDifferences.between(before, candidate, options: options))
    }

    private func canonicalMethod(_ method: SBJStructuralSemanticMethod) throws -> SBJStructuralSemanticMethod {
        let matches = methods(at: method.ownerPath).filter {
            ObjectIdentifier($0.ownerType) == ObjectIdentifier(method.ownerType) && $0.definition.identifier == method.definition.identifier
        }
        guard matches.count == 1, let canonical = matches.first else { throw SBJMethodInvocationError.unknownMethod }
        return canonical
    }

    private func invoke<Root>(_ canonical: SBJStructuralSemanticMethod, in root: Root, arguments: [Any],
                              matchingMember: (SBJStructuralSemanticMember) -> Bool,
                              requiredEffect: SBJStructuralMethodEffect?) throws -> SBJMethodInvocationResult<Root> {
        let resolved = resolve(in: root, path: canonical.ownerPath, limit: 2, matchingMember: matchingMember)
        guard !resolved.truncated, resolved.occurrences.count <= 1 else { throw SBJMethodInvocationError.ambiguousReceiver }
        guard let occurrence = resolved.occurrences.first,
              ObjectIdentifier(type(of: occurrence.value)) == ObjectIdentifier(canonical.ownerType) else { throw SBJMethodInvocationError.missingReceiver }
        if canonical.definition.isMutating {
            guard canonical.isReceiverWritable, occurrence.isWritable, occurrence.locationPath != nil else {
                throw SBJMethodInvocationError.immutableReceiver
            }
        }
        let invocation: SBJMethodInvocationResult<Any>
        if let requiredEffect {
            invocation = try SBJMethodInvocation.invokingLocal(canonical.definition.identifier, on: occurrence.value,
                                                                arguments: arguments, requiredEffect: requiredEffect)
        } else {
            invocation = try SBJMethodInvocation.invoking(canonical.definition.identifier, on: occurrence.value, arguments: arguments)
        }
        guard canonical.definition.isMutating, let location = occurrence.locationPath else {
            return .init(receiver: root, value: invocation.value)
        }
        let updated = try SBJStructuralMutation.replacing(root, at: location[...], with: invocation.receiver)
        if let checkable = updated as? any SBJInvariantCheckable {
            try checkable.invariant(at: .root)
        }
        return .init(receiver: updated, value: invocation.value)
    }
}
