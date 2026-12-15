#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathComponent: Encodable, Sendable {
    @Guide(description: "Literal key, omit for ordinal") let key: String?
    @Guide(description: "One-based ordinal, omit for key") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathDestination: Encodable, Sendable {
    @Guide(description: "Destination kind", .anyOf(["ordinal", "first", "last", "up", "down"])) let kind: String
    @Guide(description: "One-based final ordinal, only for ordinal kind") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathInsertDestination: Encodable, Sendable {
    @Guide(description: "Insertion position", .anyOf(["ordinal", "first", "last"])) let kind: String
    @Guide(description: "One-based insertion ordinal, only for ordinal kind") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathRemove: Encodable, Sendable {
    @Guide(description: "Collection or optional path; collection path if member supplied") let path: [SBJNativePathComponent]
    @Guide(description: "Immediate member key or ordinal; omit to clear the addressed optional or collection") let member: SBJNativePathComponent?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathKeys: Encodable, Sendable {
    @Guide(description: "Approximate keys, owner before owned") let keys: [String]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathAddress: Encodable, Sendable {
    @Guide(description: "Exact resolved path; empty for root") let path: [SBJNativePathComponent]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathWrite: Encodable, Sendable {
    let path: [SBJNativePathComponent]
    let value: SBJNativeScalar
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathInsert: Encodable, Sendable {
    @Guide(description: "Exact collection path") let path: [SBJNativePathComponent]
    let destination: SBJNativePathInsertDestination
    @Guide(description: "Typed value; omit for declared default") let value: SBJNativeScalar?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathMove: Encodable, Sendable {
    @Guide(description: "Exact collection path") let path: [SBJNativePathComponent]
    let member: SBJNativePathComponent
    let destination: SBJNativePathDestination
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathOperation: Encodable, Sendable {
    @Guide(description: "Transformation", .anyOf(["write", "remove", "insert", "move"])) let operation: String
    let path: [SBJNativePathComponent]
    let value: SBJNativeScalar?
    let member: SBJNativePathComponent?
    let destination: SBJNativePathDestination?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeOwnershipOperation: Encodable, Sendable {
    @Guide(description: "Ownership operation", .anyOf(["remove", "insert", "move"])) let operation: String
    let path: [SBJNativePathComponent]
    let value: SBJNativeScalar?
    let member: SBJNativePathComponent?
    let destination: SBJNativePathDestination?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathBatch: Encodable, Sendable {
    @Guide(description: "Ordered atomic transformations") let operations: [SBJNativePathOperation]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeOwnershipBatch: Encodable, Sendable {
    @Guide(description: "Ordered atomic ownership changes") let operations: [SBJNativeOwnershipOperation]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathResolveTool: Tool {
    let name = SBJPathTool.resolve.rawValue
    let description = SBJPathTool.resolve.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathKeys
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathDescribeTool: Tool {
    let name = SBJPathTool.describe.rawValue
    let description = SBJPathTool.describe.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathAddress
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathReadTool: Tool {
    let name = SBJPathTool.read.rawValue
    let description = SBJPathTool.read.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathAddress
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathWriteTool: Tool {
    let name = SBJPathTool.write.rawValue
    let description = SBJPathTool.write.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathWrite
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathRemoveTool: Tool {
    let name = SBJPathTool.remove.rawValue
    let description = SBJPathTool.remove.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathRemove
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathInsertTool: Tool {
    let name = SBJPathTool.insert.rawValue
    let description = SBJPathTool.insert.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathInsert
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathMoveTool: Tool {
    let name = SBJPathTool.move.rawValue
    let description = SBJPathTool.move.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathMove
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathTransformTool: Tool {
    let name = SBJPathTool.transform.rawValue
    let description = SBJPathTool.transform.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativePathBatch
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathOwnershipTool: Tool {
    let name = SBJPathTool.ownership.rawValue
    let description = SBJPathTool.ownership.explanation
    let relay: SBJNativeToolRelay
    typealias Arguments = SBJNativeOwnershipBatch
    @concurrent
    func call(arguments: Arguments) async throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try await relay.execute(name: name, arguments: encoder.encode(arguments))
    }
}

#endif
