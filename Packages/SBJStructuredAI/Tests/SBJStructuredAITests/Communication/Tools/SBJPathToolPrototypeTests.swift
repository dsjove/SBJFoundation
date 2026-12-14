import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Path registration prototype")
struct SBJPathToolPrototypeTests {
    @Test func exactRegistrationShapeAndReadableAudit() throws {
        let definitions = SBJPathToolPrototype.definitions
        #expect(definitions.map(\.name) == ["resolve", "describe", "read", "write"])
        for definition in definitions {
            let schema = try #require(JSONSerialization.jsonObject(with: definition.schema) as? [String: Any])
            let properties = try #require(schema["properties"] as? [String: Any])
            let expected: Set<String> = definition.name == "resolve" ? ["keys"] : definition.name == "write" ? ["path", "value"] : ["path"]
            #expect(Set(properties.keys) == expected)
            #expect(Set(schema["required"] as? [String] ?? []) == expected)
        }
        #expect(SBJPathToolPrototype.matches(definitions))
        #expect(!SBJPathToolPrototype.matches([SBJStructuralTool.resolve.definition]))
        let audit = SBJAIProviderSessionConfiguration(instructions: SBJPathToolPrototype.guidance, tools: definitions).auditDescription
        #expect(audit.contains("Instruction revision: 3"))
        #expect(audit.contains("Tooling revision: 2"))
        #expect(audit.contains("measurement-only prototype"))
        #expect(!audit.contains("base64"))
        #expect(!audit.contains("declarationID"))
    }

    @Test func explicitNativeMeasurementSelection() {
        #expect(SBJAIConfiguration(initialSchema: .dataDefinition).usesPathRegistrationPrototype)
        #expect(!SBJAIConfiguration().usesPathRegistrationPrototype)
        #expect(!SBJAIConfiguration(communication: .guided, initialSchema: .dataDefinition).usesPathRegistrationPrototype)
        #expect(!SBJAIConfiguration(initialSchema: .dataDefinition, encoding: .jsonSchema).usesPathRegistrationPrototype)
    }
}

#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Suite("Native path registration prototype")
@MainActor
struct SBJNativePathToolPrototypeTests {
    @Test func nativeRegistrationAndExecutionGuard() async throws {
        let tools = try SBJNativeTools(definitions: SBJPathToolPrototype.definitions, relay: SBJNativeToolRelay())
        #expect(tools.map { $0.name } == ["resolve", "describe", "read", "write"])
        await #expect(throws: SBJAIError.notImplemented) {
            _ = try await SBJPrototypeResolveTool().call(arguments: .init(keys: ["Name"]))
        }
        let provider = SBJAppleAIProvider(model: SystemLanguageModel.default, fallback: { .unavailable })
        await #expect(throws: SBJAIError.notImplemented) {
            _ = try await provider.makeSession(configuration: .init(instructions: SBJPathToolPrototype.guidance, tools: SBJPathToolPrototype.definitions))
        }
    }
}
#endif
