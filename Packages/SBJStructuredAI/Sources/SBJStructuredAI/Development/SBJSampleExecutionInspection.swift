#if DEBUG
import SBJStructuredSemantics
import Foundation
import Observation
import SBJStructure

/// Development-only deterministic execution using the shared recipe sample.
@MainActor @Observable
package final class SBJSampleExecutionInspection {
    package private(set) var sample = SBJStructureSampleModel()
    package private(set) var revision = 1
    package private(set) var simulatedPrints = 0
    package private(set) var result = ""
    package private(set) var review: SBJAIReview?
    @ObservationIgnored private var actor: SBJRuntimeSchemaActor<SBJStructureSampleModel>?
    private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
    package init() {}
    private func runtime() -> SBJRuntimeSchemaActor<SBJStructureSampleModel> {
        if let actor { return actor }
        let handler = SBJAICommandHandler(resolve: { _ in .init(id: "demo", title: "Simulated recipe printer") },
            validate: { request in
                let copies = try JSONDecoder().decode([Int].self, from: request.selection.arguments)
                guard copies.count == 1, (1...5).contains(copies[0]) else { throw SBJAIError.unexpectedModelOutput }
            }, authorize: { _ in true }, dispatch: { [weak self] request, completion in
                guard let self, let copies = try? JSONDecoder().decode([Int].self, from: request.selection.arguments),
                      copies.count == 1, (1...5).contains(copies[0]) else { completion(.notExecuted("Invalid simulation request")); return }
                self.simulatedPrints += copies[0]
                completion(.executed("Simulated print; no physical printer contacted."))
            })
        let host = SBJAIHost<SBJStructureSampleModel>(read: { [weak self] in
            guard let self else { return nil }
            return .init(id: "recipe-demo", revision: self.revision, content: self.sample, isolation: .valueSemantic, allowsEditing: true)
        }, commit: { [weak self] candidate, expected in
            guard let self, expected.id == "recipe-demo", self.revision == expected.revision else { throw SBJAIError.operationInProgress }
            self.sample = candidate; self.revision += 1
        }, authorizeMethod: { _, effect in effect == .documentMutation || effect == .externalCommand }, commands: handler)
        let actor = SBJRuntimeSchemaActor(source: source, host: host)
        self.actor = actor
        return actor
    }
    package func proposeServings(_ servings: Int) async {
        await propose(path: [.property("servings")]) { .value($0, .assign(.signed(Int64(servings)))) }
    }
    package func proposePrint(_ copies: Int) async {
        guard let method = source.catalog.methods(at: []).first(where: { $0.definition.sourceName == "requestRecipePrint" }) else {
            result = "Install the shared sample command declaration first."; return
        }
        await propose(path: []) { .method(.init(receiver: $0, method: method.definition.identifier, arguments: [.signed(Int64(copies))], intent: .command)) }
    }
    private func propose(path: SBJDeclarationPath, operation: (SBJInstanceAddress) -> SBJExecutionRequest) async {
        let actor = runtime()
        guard review == nil else { return }
        let selection = await actor.respond(to: .selection(.resolve(.declaration(.path(path), members: []), page: .init(offset: 0, limit: 2))))
        guard case .selection(.resolved(let page)) = selection, page.elements.count == 1, let target = page.elements.first else {
            result = String(describing: selection); return
        }
        result = String(describing: await actor.respond(to: .execute(operation(target.address))))
        review = actor.pendingReview
    }
    package func resolve(_ decision: SBJAIReviewDecision) async {
        guard let review, let actor else { return }
        do { result = String(describing: try await actor.resolveReview(review.id, decision: decision)) }
        catch { result = String(describing: error) }
        self.review = actor.pendingReview
    }
    package func externalChange() {
        revision += 1
        actor?.invalidateRuntime()
        review = nil
        result = "External revision changed; pending proposal and references invalidated."
    }
}
#endif
