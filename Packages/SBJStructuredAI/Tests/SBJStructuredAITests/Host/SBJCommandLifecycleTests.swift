#if DEBUG
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
@Suite("External command dispatch lifecycle")
struct SBJCommandLifecycleTests {
    @Test func indeterminateDispatchCannotBeRepeated() throws {
        let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        // Transport-only fixture: the actor separately checks external-command classification.
        let method = try #require(source.catalog.methods.first)
        let selection = SBJAICommandSelection(id: UUID(), documentID: "recipe", revision: 1,
            method: method, instancePath: [], receiverIdentityPath: [], receiverIsPositional: false, arguments: Data("[]".utf8))
        let destination = SBJAICommandDestination(id: "test", title: "Test destination")
        var completion: SBJAICommandHandler.Completion?
        var dispatches = 0
        let handler = SBJAICommandHandler(resolve: { _ in destination }, validate: { _ in }, authorize: { _ in true }, dispatch: { _, callback in
            dispatches += 1
            completion = callback
        })
        let request = try handler.prepare(selection)
        let lifecycle = SBJCommandLifecycle()
        var results: [SBJAICommandAcknowledgment] = []
        lifecycle.observer = { _, result in results.append(result) }
        try lifecycle.dispatch(request, handler: handler)
        #expect(!lifecycle.canDispatch)
        completion?(.indeterminate("unknown"))
        #expect(!lifecycle.canDispatch)
        #expect(throws: (any Error).self) { try lifecycle.dispatch(request, handler: handler) }
        completion?(.executed("confirmed"))
        #expect(lifecycle.canDispatch)
        #expect(throws: (any Error).self) { try lifecycle.dispatch(request, handler: handler) }
        completion?(.notExecuted("duplicate callback"))
        #expect(dispatches == 1)
        #expect(results == [.indeterminate("unknown"), .executed("confirmed")])
    }
}
#endif
