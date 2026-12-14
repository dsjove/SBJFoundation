#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
final class SBJNativeToolRelay {
    private var active: (id: UUID, handler: SBJAIExecuteTool)?
    func begin(_ handler: @escaping SBJAIExecuteTool) -> UUID {
        let id = UUID()
        active = (id, handler)
        return id
    }
    func end(_ id: UUID) { if active?.id == id { active = nil } }
    func execute(name: String, arguments: Data) async throws -> String {
        try Task.checkCancellation()
        guard let active else { throw SBJAIError.unsupportedModelInput }
        let result = try await active.handler(.init(id: UUID().uuidString, name: name, arguments: arguments))
        try Task.checkCancellation()
        guard self.active?.id == active.id else { throw CancellationError() }
        return result
    }
}

// Native types mirror the neutral JSON contract. Generable validates shape;
// the bridge validates discriminators, exact addresses, selection and authority.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeScalar: Encodable, Sendable {
    @Guide(description: "Literal value kind", .anyOf(SBJWireScalar.Kind.allCases.map(\.rawValue)))
    let kind: String
    @Guide(description: "Literal string value; composite kinds contain JSON as described in instructions")
    let value: String
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeMember: Encodable, Sendable {
    @Guide(description: "Zero-based member step index in the canonical declaration path")
    let stepIndex: Int
    @Guide(description: "Member selector kind", .anyOf(SBJWireMember.Kind.allCases.map(\.rawValue)))
    let kind: String
    @Guide(description: "Exact identity, title or literal substring; omit otherwise")
    let text: String?
    @Guide(description: "Zero-based ordinal; omit otherwise")
    let ordinal: Int?
    @Guide(description: "Typed literal for dictionaryKey or fieldEquals; omit otherwise")
    let key: SBJNativeScalar?
    @Guide(description: "Declared field ID for a field predicate; omit otherwise")
    let fieldID: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeDiscoverTool: Tool {
    let name = SBJStructuralTool.discover.rawValue
    let description = SBJStructuralTool.discover.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = DiscoverArguments
    @Generable
    struct DiscoverArguments: Encodable, Sendable {
        @Guide(description: "Static discovery action", .anyOf(SBJWireDiscovery.Action.allCases.map(\.rawValue))) let action: String
        @Guide(description: "Exact declaration ordinal for inspect/children/descendants") let declarationID: Int?
        @Guide(description: "Exact primary names or canonical keys for match") let components: [String]?
        @Guide(description: "Inspection facets: structure, nomenclature, constraints, operations, relationships; omit for all") let facets: [String]?
        @Guide(description: "Zero-based page offset; omit initially") let offset: Int?
        @Guide(description: "Small page size, 1 to 32; default 8") let limit: Int?
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeResolveTool: Tool {
    let name = SBJStructuralTool.resolve.rawValue
    let description = SBJStructuralTool.resolve.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = ResolveArguments
    @Generable
    struct ResolveArguments: Encodable, Sendable {
        @Guide(description: "True to page previously communicated reference addresses; omit all target selectors") let history: Bool?
        @Guide(description: "Declaration ordinal; omit when using referenceIDs") let declarationID: Int?
        @Guide(description: "Explicit selectors for member steps; omit if none") let members: [SBJNativeMember]?
        @Guide(description: "Previously returned reference IDs; omit when selecting by declaration") let referenceIDs: [String]?
        @Guide(description: "Zero-based page offset; omit initially") let offset: Int?
        @Guide(description: "Small page size, 1 to 32; default 8") let limit: Int?
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeReadTool: Tool {
    let name = SBJStructuralTool.read.rawValue
    let description = SBJStructuralTool.read.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = ReadArguments
    @Generable
    struct ReadArguments: Encodable, Sendable {
        @Guide(description: "Declaration ordinal; omit when using referenceIDs") let declarationID: Int?
        @Guide(description: "Explicit selectors for member steps; omit if none") let members: [SBJNativeMember]?
        @Guide(description: "Previously returned reference IDs; omit when selecting by declaration") let referenceIDs: [String]?
        @Guide(description: "Read projection", .anyOf(SBJWireRead.Projection.allCases.map(\.rawValue))) let projection: String
        @Guide(description: "Explicit descendant declaration IDs for properties projection") let propertyIDs: [Int]?
        @Guide(description: "Zero-based page offset; omit initially") let offset: Int?
        @Guide(description: "Small page size, 1 to 32; default 8") let limit: Int?
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeCalculateTool: Tool {
    let name = SBJStructuralTool.calculate.rawValue
    let description = SBJStructuralTool.calculate.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = CalculateArguments
    @Generable
    struct CalculateArguments: Encodable, Sendable {
        @Guide(description: "Receiver declaration ordinal; omit when using a reference") let declarationID: Int?
        @Guide(description: "Explicit receiver member selectors; omit if none") let members: [SBJNativeMember]?
        @Guide(description: "One previously resolved receiver reference ID; omit when selecting by declaration") let referenceIDs: [String]?
        @Guide(description: "Exact method sourceName from the declaration") let sourceName: String
        @Guide(description: "Exact ordered parameter type names from the method identifier") let parameterTypes: [String]
        @Guide(description: "Exact ordered parameter labels; empty string for nil") let parameterLabels: [String]
        @Guide(description: "Exact method identifier returnType") let returnType: String
        @Guide(description: "Every explicit typed argument in declaration order") let arguments: [SBJNativeScalar]
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeCommandTool: Tool {
    let name = SBJStructuralTool.command.rawValue
    let description = SBJStructuralTool.command.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = CommandArguments
    @Generable
    struct CommandArguments: Encodable, Sendable {
        @Guide(description: "Receiver declaration ordinal; omit when using a reference") let declarationID: Int?
        @Guide(description: "Explicit receiver member selectors; omit if none") let members: [SBJNativeMember]?
        @Guide(description: "One previously resolved receiver reference ID; omit when selecting by declaration") let referenceIDs: [String]?
        @Guide(description: "Exact method sourceName from the declaration") let sourceName: String
        @Guide(description: "Exact ordered parameter type names from the method identifier") let parameterTypes: [String]
        @Guide(description: "Exact ordered parameter labels; empty string for nil") let parameterLabels: [String]
        @Guide(description: "Exact method identifier returnType") let returnType: String
        @Guide(description: "Every explicit typed argument in declaration order") let arguments: [SBJNativeScalar]
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeMutationOperation: Encodable, Sendable {
    @Guide(description: "Previously resolved current reference ID") let referenceID: String
    @Guide(description: "Exact mutation operation name from instructions") let operation: String
    @Guide(description: "Ordered typed operands, empty for no arguments") let operands: [SBJNativeScalar]
    @Guide(description: "Zero-based destination index for insert or move only") let index: Int?
    @Guide(description: "Exact current member identity for member operations only") let memberIdentity: String?
    @Guide(description: "Exact method source name for method operation only") let sourceName: String?
    let parameterTypes: [String]?
    let parameterLabels: [String]?
    let returnType: String?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativeMutationTool: Tool {
    let name = SBJStructuralTool.mutate.rawValue
    let description = SBJStructuralTool.mutate.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = MutationArguments
    @Generable
    struct MutationArguments: Encodable, Sendable {
        @Guide(description: "One atomic transaction of explicitly requested operations") let operations: [SBJNativeMutationOperation]
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { try await relay.execute(name: name, arguments: encode(arguments)) }
}

private func encode<T: Encodable>(_ arguments: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(arguments)
}

// Registration-only native schema stubs. Never invoke the legacy actor.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJPrototypePathArguments: Encodable, Sendable {
    @Guide(description: "Exact resolved key path") let path: [String]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJPrototypeResolveTool: Tool {
    let name = SBJPathToolPrototype.resolve.rawValue
    let description = SBJPathToolPrototype.resolve.explanation
    @Generable
    struct Arguments: Encodable, Sendable {
        @Guide(description: "Ordered keys, owner before owned") let keys: [String]
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { throw SBJAIError.notImplemented }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJPrototypeDescribeTool: Tool {
    let name = SBJPathToolPrototype.describe.rawValue
    let description = SBJPathToolPrototype.describe.explanation
    typealias Arguments = SBJPrototypePathArguments
    @concurrent
    func call(arguments: Arguments) async throws -> String { throw SBJAIError.notImplemented }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJPrototypeReadTool: Tool {
    let name = SBJPathToolPrototype.read.rawValue
    let description = SBJPathToolPrototype.read.explanation
    typealias Arguments = SBJPrototypePathArguments
    @concurrent
    func call(arguments: Arguments) async throws -> String { throw SBJAIError.notImplemented }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJPrototypeValue: Encodable, Sendable {
    let kind: String
    let value: String
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJPrototypeWriteTool: Tool {
    let name = SBJPathToolPrototype.write.rawValue
    let description = SBJPathToolPrototype.write.explanation
    @Generable
    struct Arguments: Encodable, Sendable {
        @Guide(description: "Exact resolved key path") let path: [String]
        @Guide(description: "Typed literal value") let value: SBJPrototypeValue
    }
    @concurrent
    func call(arguments: Arguments) async throws -> String { throw SBJAIError.notImplemented }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
func SBJNativeTools(definitions: [SBJAIToolDefinition], relay: SBJNativeToolRelay) throws -> [any Tool] {
    if SBJPathToolPrototype.matches(definitions) {
        return [SBJPrototypeResolveTool(), SBJPrototypeDescribeTool(), SBJPrototypeReadTool(), SBJPrototypeWriteTool()]
    }
    return try definitions.map { definition -> any Tool in
        guard let tool = SBJStructuralTool(rawValue: definition.name), definition == tool.definition else { throw SBJAIError.unsupportedModelInput }
        switch tool {
        case .discover: return SBJNativeDiscoverTool(relay: relay)
        case .resolve: return SBJNativeResolveTool(relay: relay)
        case .read: return SBJNativeReadTool(relay: relay)
        case .calculate: return SBJNativeCalculateTool(relay: relay)
        case .mutate: return SBJNativeMutationTool(relay: relay)
        case .command: return SBJNativeCommandTool(relay: relay)
        }
    }
}
#endif
