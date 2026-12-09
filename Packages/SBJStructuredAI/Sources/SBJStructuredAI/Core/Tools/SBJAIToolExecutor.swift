import Foundation

/// A validated, provider-independent invocation. Native adapters translate their
/// generated arguments into these requests without changing the wire contract.
enum SBJAIToolInvocation: Sendable {
    case readValue([String]), readKeys([String]), readDescription([String]), readCollectionState([String])
    case findPaths(String)
    case discoverStructure([String], Int)
    case findMembers([String], String, Int)
    case mutateValue([String], String)
    case mutateCollection(SBJCollectionMutationRequest)

    var evaluationPath: [String]? {
        switch self {
        case .readValue(let path), .readKeys(let path), .readDescription(let path), .readCollectionState(let path), .discoverStructure(let path, _), .findMembers(let path, _, _), .mutateValue(let path, _): path
        case .mutateCollection(let request): request.keyPath
        case .findPaths: nil
        }
    }

    var id: SBJAIToolID {
        switch self {
        case .readValue: .readValue
        case .readKeys: .readKeys
        case .readDescription: .readDescription
        case .readCollectionState: .readCollectionState
        case .findPaths: .findPaths
        case .discoverStructure: .discoverStructure
        case .findMembers: .findMembers
        case .mutateValue: .mutateValue
        case .mutateCollection: .mutateCollection
        }
    }
}

struct SBJAIToolExecutor: Sendable {
    let context: SBJAIToolContext
    let leafMutation: (@MainActor @Sendable ([String], String) async throws -> String)?
    let collectionMutation: (@MainActor @Sendable (SBJCollectionMutationRequest) async throws -> String)?

    @concurrent
    func execute(_ invocation: SBJAIToolInvocation, diagnosticArguments: String) async throws -> String {
        try await context.trace.record(name: invocation.id.rawValue, arguments: diagnosticArguments, keyPath: invocation.evaluationPath) {
            let reader = SBJAIReadExecutor(context: context)
            switch invocation {
            case .readValue(let path): return try await reader.execute(.read, keyPath: path)
            case .readKeys(let path): return try await reader.execute(.keys, keyPath: path)
            case .readDescription(let path): return try await reader.execute(.describe, keyPath: path)
            case .readCollectionState(let path): return try await reader.execute(.count, keyPath: path)
            case .findPaths(let query): return try await SBJAISemanticSearchExecutor(context: context).execute(query)
            case .discoverStructure(let path, let offset):
                return try await SBJAIDiscoveryExecutor(context: context).structure(path: path, offset: offset)
            case .findMembers(let path, let query, let offset):
                return try await SBJAIDiscoveryExecutor(context: context).members(path: path, query: query, offset: offset)
            case .mutateValue(let path, let value):
                return try await propose {
                    guard let leafMutation else { return context.structuralEncoding.encodeReadResult(.error("Mutation is unavailable.")) }
                    return try await leafMutation(path, value)
                }
            case .mutateCollection(let request):
                return try await propose {
                    guard let collectionMutation else { return context.structuralEncoding.encodeReadResult(.error("Mutation is unavailable.")) }
                    return try await collectionMutation(request)
                }
            }
        }
    }

    @concurrent
    private func propose(_ operation: @Sendable () async throws -> String) async throws -> String {
        try Task.checkCancellation()
        do { return try await operation() }
        catch SBJLeafMutationError.resolution(let result) { return context.structuralEncoding.encodeReadResult(result) }
        catch is CancellationError { throw CancellationError() }
        catch { return context.structuralEncoding.encodeReadResult(.error(error.localizedDescription)) }
    }
}

extension SBJAISessionToolsRequest {
    /// Retains the existing policy: mutation tools are registered together.
    var toolIDs: [SBJAIToolID] {
        SBJAIToolID.allCases.filter {
            switch $0 {
            case .mutateValue, .mutateCollection: leafMutation != nil && collectionMutation != nil
            default: true
            }
        }
    }

    func executor(tokenCount: @escaping @Sendable (String) async throws -> Int?,
                  contextCapacity: @escaping @Sendable () async throws -> Int?) -> SBJAIToolExecutor {
        let allowsMutation = leafMutation != nil && collectionMutation != nil
        return .init(context: .init(snapshot: snapshot, semanticMatching: semanticMatching, isCurrent: isCurrent, structuralEncoding: structuralEncoding,
                                    trace: trace, tokenCount: tokenCount, contextCapacity: contextCapacity),
                     leafMutation: allowsMutation ? leafMutation : nil,
                     collectionMutation: allowsMutation ? collectionMutation : nil)
    }
}

extension SBJAIToolInvocation {
    private struct Arguments: Decodable {
        let keyPath: [String]
        let value: String?
        let operation: String?
        let member: String?
        let position: Int?
        let offset: Int?
        let query: String?
    }

    enum ArgumentError: Error {
        case invalidObject, unexpectedField, missingRequiredField
    }

    /// Entry point for providers that emit JSON rather than native Swift arguments.
    static func decode(id: SBJAIToolID, json: Data) throws -> Self {
        guard let object = try JSONSerialization.jsonObject(with: json) as? [String: Any] else {
            throw ArgumentError.invalidObject
        }
        guard Set(object.keys).isSubset(of: Set(id.fields.map(\.name))) else {
            throw ArgumentError.unexpectedField
        }
        guard id.fields.filter(\.required).allSatisfy({ field in
            object[field.name].map { !($0 is NSNull) } ?? false
        }) else { throw ArgumentError.missingRequiredField }
        if id == .findPaths {
            guard let query = object["query"] as? String else { throw ArgumentError.invalidObject }
            return .findPaths(query)
        }
        let args = try JSONDecoder().decode(Arguments.self, from: json)
        switch id {
        case .readValue: return .readValue(args.keyPath)
        case .readKeys: return .readKeys(args.keyPath)
        case .readDescription: return .readDescription(args.keyPath)
        case .readCollectionState: return .readCollectionState(args.keyPath)
        case .findPaths: throw ArgumentError.invalidObject // Decoded above.
        case .discoverStructure:
            guard let offset = args.offset, offset >= 0 else { throw ArgumentError.invalidObject }
            return .discoverStructure(args.keyPath, offset)
        case .findMembers:
            guard let offset = args.offset, offset >= 0, let query = args.query else { throw ArgumentError.invalidObject }
            return .findMembers(args.keyPath, query, offset)
        case .mutateValue:
            guard let value = args.value else { throw ArgumentError.missingRequiredField }
            return .mutateValue(args.keyPath, value)
        case .mutateCollection:
            guard let operation = args.operation else { throw ArgumentError.missingRequiredField }
            return .mutateCollection(.init(keyPath: args.keyPath, operation: operation,
                                           member: args.member, position: args.position, value: args.value))
        }
    }
}
