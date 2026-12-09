import Foundation

/// A live collection member, using the existing structural identity policy.
/// The title is for discovery; the identity is for selection, never a synonym.
public struct SBJStructuralSemanticMember {
    public let declarationPath: [SBJStructuralSemanticStep]
    public let identity: String
    public let location: String
    public let title: String
    public var semanticKey: String? { title.isEmpty ? nil : title }
    public let dictionaryKey: Any?
    public let isPositional: Bool
}

/// A resolved occurrence in the supplied snapshot. Locations are not durable
/// across edits. Re-resolve stable identities and guard positional revisions
/// before handing locations to SBJStructuralMutation.
public struct SBJStructuralSemanticOccurrence {
    public let declarationPath: [SBJStructuralSemanticStep]
    public let identityPath: [String]
    /// Dictionary key projections are descriptive, not replacement locations.
    public let locationPath: [String]?
    public let displayPath: [String]
    public let members: [SBJStructuralSemanticMember]
    public let value: Any
    public let isWritable: Bool
    public var isPositional: Bool { members.contains { $0.isPositional } }
    /// Immediate collection count; nil for a noncollection or atomic boundary.
    public var collectionCount: Int? { SBJStructuralType.collectionCount(of: value) }
}

public struct SBJStructuralSemanticResolution {
    public let occurrences: [SBJStructuralSemanticOccurrence]
    /// More matching occurrences existed than the requested result limit.
    public let truncated: Bool
}

public extension SBJStructuralSemanticCatalog {
    /// Resolve only the specified declaration path, using generated property,
    /// collection and enum accessors. Empty collections, unset intermediate
    /// optionals and inactive enum cases produce no occurrences. An optional
    /// at the endpoint is returned intact, including nil. All matching members
    /// are returned unless the consumer supplies a member predicate.
    /// The predicate receives canonical identities as well as human titles;
    /// consumers must not silently choose a member on an ambiguous match.
    func resolve(in root: Any, path: [SBJStructuralSemanticStep], limit: Int = 100,
                 matchingMember: (SBJStructuralSemanticMember) -> Bool = { _ in true }) -> SBJStructuralSemanticResolution {
        guard ObjectIdentifier(type(of: root)) == ObjectIdentifier(rootType),
              let declaration = declaration(at: path), limit > 0 else {
            return .init(occurrences: [], truncated: false)
        }
        let canonicalPath = declaration.path
        let explicitSteps = Self.explicitSteps(in: canonicalPath, requested: path) ?? []
        let explicitEndpoint = canonicalPath.last == .optionalMember
        var results: [SBJStructuralSemanticOccurrence] = []
        var truncated = false

        func walk(_ value: Any, remaining: ArraySlice<SBJStructuralSemanticStep>,
                  ids: [String], locations: [String]?, displays: [String],
                  members: [SBJStructuralSemanticMember], hints: [SBJPropertyHint],
                  constraints: [SBJPropertyConstraint]) {
            guard !truncated else { return }
            guard let step = remaining.first else {
                if results.count == limit { truncated = true; return }
                results.append(.init(declarationPath: canonicalPath, identityPath: ids, locationPath: locations,
                    displayPath: displays, members: members, value: value,
                    isWritable: declaration.isWritable && locations != nil))
                return
            }
            let runtimeType = type(of: value)
            guard !SBJStructuralType.isAtomic(runtimeType) else { return }
            switch step {
            case .optionalMember:
                guard case .optional? = SBJStructuralType.container(of: runtimeType),
                      let container = value as? any SBJStructuralValueContainer,
                      let child = container.sbjStructuralChildren(itemTitleKey: SBJStructuralCollectionKeys.optionalTitle(in: hints), itemIdentifierKey: nil).first else { return }
                let member = SBJStructuralSemanticMember(declarationPath: Array(canonicalPath.prefix(canonicalPath.count - remaining.count + 1)), identity: child.identity, location: child.location, title: child.title, dictionaryKey: nil, isPositional: false)
                guard !explicitSteps.contains(canonicalPath.count - remaining.count) || matchingMember(member) else { return }
                let innerHints = hints.filter { if case .optionalElementName = $0 { return false }; return true }
                let innerConstraints = constraints.filter { if case .optionalRules = $0 { return false }; return true }
                walk(child.value, remaining: remaining.dropFirst(), ids: ids, locations: explicitEndpoint ? locations.map { $0 + ["optional:member"] } : locations,
                     displays: child.title.isEmpty ? displays : displays + [child.title], members: members + [member], hints: innerHints, constraints: innerConstraints)
            case .property(let name):
                guard let structure = value as? any SBJStructured,
                      let child = semanticProperty(name, in: structure, options: options) else { return }
                walk(child.value, remaining: remaining.dropFirst(), ids: ids + [child.identity],
                     locations: locations.map { $0 + [child.location] }, displays: displays + [child.title],
                     members: members, hints: child.hints, constraints: child.constraints)
            case .member:
                guard let container = value as? any SBJStructuralValueContainer else { return }
                let children = container.sbjStructuralChildren(itemTitleKey: SBJStructuralCollectionKeys.title(in: hints),
                    itemIdentifierKey: SBJStructuralCollectionKeys.identifier(in: constraints),
                    identityKeyPath: SBJStructuralCollectionKeys.identityKeyPath(in: hints))
                let projection = SBJConstraintProjection(constraints)
                for child in children {
                    if truncated { break }
                    let member = SBJStructuralSemanticMember(declarationPath: Array(canonicalPath.prefix(canonicalPath.count - remaining.count + 1)),
                        identity: child.identity, location: child.location, title: child.title,
                        dictionaryKey: child.dictionaryKey, isPositional: child.isPositional)
                    guard matchingMember(member) else { continue }
                    var tail = remaining.dropFirst()
                    var nextValue = child.value
                    var nextLocations = locations.map { $0 + [child.location] }
                    var nextIDs = ids + [child.identity]
                    var nextDisplays = displays + [child.title]
                    var nextConstraints = projection.collectionElement.constraints
                    if case .dictionary? = SBJStructuralType.container(of: runtimeType) {
                        switch tail.first {
                        case .dictionaryKey?:
                            guard let key = child.dictionaryKey else { continue }
                            nextValue = key; nextLocations = nil
                            nextIDs.append("dictionaryKey"); nextDisplays.append("Key")
                            nextConstraints = projection.dictionaryKey.constraints
                        case .dictionaryValue?:
                            nextConstraints = projection.dictionaryValue.constraints
                        default: continue
                        }
                        tail = tail.dropFirst()
                    }
                    walk(nextValue, remaining: tail, ids: nextIDs, locations: nextLocations,
                         displays: nextDisplays, members: members + [member], hints: [], constraints: nextConstraints)
                }
            case .enumPayload(let caseName, let name):
                guard let enumeration = value as? any SBJStructuredEnum,
                      enumeration.sbjCaseName == caseName,
                      let child = enumeration.sbjActiveAssociatedChildren().first(where: { $0.title == name }) else { return }
                let components = ["case:\(caseName)", child.identity]
                walk(child.value, remaining: remaining.dropFirst(), ids: ids + components,
                     locations: locations.map { $0 + ["case:\(caseName)", child.location] },
                     displays: displays + [name], members: members, hints: [], constraints: [])
            case .dictionaryKey, .dictionaryValue:
                return // Only valid immediately after a dictionary member.
            }
        }
        walk(root, remaining: canonicalPath[...], ids: [], locations: [], displays: [], members: [], hints: [], constraints: [])
        return .init(occurrences: results, truncated: truncated)
    }
}

private struct SemanticPropertyValue {
    let value: Any
    let identity: String
    let location: String
    let title: String
    let hints: [SBJPropertyHint]
    let constraints: [SBJPropertyConstraint]
}

private func semanticProperty<Root: SBJStructured>(_ name: String, in root: Root, options: SBJTraversalOptions) -> SemanticPropertyValue? {
    guard let property = SBJStructuralTraversal.definition(of: Root.self, options: options).first(where: { $0.sourceName == name }) else { return nil }
    return .init(value: property.metadata.value(in: root), identity: property.identityComponent,
                 location: property.locationComponent, title: property.displayName,
                 hints: property.hints, constraints: property.constraints)
}
