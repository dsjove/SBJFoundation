import Foundation

/// A session-scoped tool registration for external providers. Providers cannot
/// bypass the shared executor or register disabled mutation operations.
public struct SBJAIProviderTool: Sendable {
    public let descriptor: SBJAIToolDescriptor
    public let argumentSchema: Data
    private let invoke: @Sendable (Data) async throws -> String

    init(descriptor: SBJAIToolDescriptor, argumentSchema: Data,
         invoke: @escaping @Sendable (Data) async throws -> String) {
        self.descriptor = descriptor
        self.argumentSchema = argumentSchema
        self.invoke = invoke
    }

    @concurrent
    public func call(arguments: Data) async throws -> String {
        try await invoke(arguments)
    }
}

public extension SBJAISessionToolsRequest {
    /// The metrics must measure the selected provider, not Apple's model.
    func portableTools(tokenCount: @escaping @Sendable (String) async throws -> Int?,
                       contextCapacity: @escaping @Sendable () async throws -> Int?) throws -> [SBJAIProviderTool] {
        let executor = executor(tokenCount: tokenCount, contextCapacity: contextCapacity)
        return try toolIDs.map { id in
            SBJAIProviderTool(descriptor: id.descriptor, argumentSchema: try id.jsonArgumentSchema(), invoke: { json in
                let invocation = try SBJAIToolInvocation.decode(id: id, json: json)
                return try await executor.execute(invocation, diagnosticArguments: String(decoding: json, as: UTF8.self))
            })
        }
    }
}
