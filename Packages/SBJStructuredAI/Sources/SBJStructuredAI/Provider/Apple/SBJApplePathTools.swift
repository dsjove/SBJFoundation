#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

// Native argument guides are part of the model-visible generation schema.
// Explain meaning that the property name/type does not convey; use native
// constraints for legal choices and keep descriptions short. Neither generated
// shape nor a well-formed key establishes semantic correctness or permission.
// Apple: https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling
// Apple: https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation
// Apple: https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window
//
// The approximate-key array is intentionally simpler than exact path operands.
// Review the latter for model usability (nested optionals, discriminator
// combinations, composite string payloads) without conflating approximate
// resolution with exact navigation. Compare native registration and argument
// correctness before changing the common wire contract.

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathComponent: Encodable, Sendable {
    @Guide(description: "Literal key; omit for ordinal") let key: String?
    @Guide(description: "One-based ordinal; omit for key") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathDestination: Encodable, Sendable {
    @Guide(description: "Destination kind", .anyOf(["ordinal", "first", "last", "up", "down"])) let kind: String
    @Guide(description: "One-based final ordinal") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathInsertDestination: Encodable, Sendable {
    @Guide(description: "Destination kind", .anyOf(["ordinal", "first", "last"])) let kind: String
    @Guide(description: "One-based insertion ordinal") let ordinal: Int?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathRemove: Encodable, Sendable {
    @Guide(description: "Resolved collection or optional key path") let path: [SBJNativePathComponent]
    @Guide(description: "Immediate member") let member: SBJNativePathComponent?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathKeys: Encodable, Sendable {
    @Guide(description: "Approximate keys in ownership order") let keys: [String]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathAddress: Encodable, Sendable {
    @Guide(description: "Resolved key path") let path: [SBJNativePathComponent]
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
    @Guide(description: "Resolved collection key path") let path: [SBJNativePathComponent]
    let destination: SBJNativePathInsertDestination
    let value: SBJNativeScalar?
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativePathMove: Encodable, Sendable {
    @Guide(description: "Resolved collection key path") let path: [SBJNativePathComponent]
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
    @Guide(description: "Ordered transformations") let operations: [SBJNativePathOperation]
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
struct SBJNativeOwnershipBatch: Encodable, Sendable {
    @Guide(description: "Ordered ownership changes") let operations: [SBJNativeOwnershipOperation]
}

// A native Tool result is fed back into the same inference by Apple. Returning
// successfully is not a terminal response. String is a supported output type;
// projected YAML is our policy, not a Foundation Models requirement. Evaluate
// alternatives with equivalent semantics and the same task, not by hiding
// incomplete paths or changing the authority of the result.
// https://developer.apple.com/documentation/foundationmodels/tool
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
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
        let result = try await relay.execute(name: name, arguments: encoder.encode(arguments))
        try await relay.callbackReturning(name: name)
        return result
    }
}

#endif
