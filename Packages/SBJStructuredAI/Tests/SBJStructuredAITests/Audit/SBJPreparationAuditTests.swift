import Foundation
import Testing
@testable import SBJStructuredAI

@Suite("Preparation audit") @MainActor
struct SBJPreparationAuditTests {
    private enum Failure: Error { case unavailable }

    @Test func optionalMeasurementsPreserveUnknownAndFailure() async throws {
        var events: [(SBJAIAudit.Event.Kind, String)] = []
        var index = SBJAuditContentIndex()
        let audit = SBJPreparationAudit(sink: { kind, summary, contents in
            let id = UUID()
            events.append((kind, index.render(summary, contents: contents, eventID: id)))
            return id
        })
        let known = try await audit.measure("known") { 12 }
        let unsupported = try await audit.measure("unsupported") { nil }
        let invalid = try await audit.measure("invalid") { -1 }
        let unavailable = try await audit.measure("unavailable") { throw Failure.unavailable }
        audit.flush("Measurements")
        #expect(events.filter { $0.0 == .resourceMeasurement }.count == 1)
        #expect(known == 12)
        #expect(unsupported == nil && invalid == nil && unavailable == nil)
        #expect(events.contains { $0.1.contains("known: 12") })
        #expect(events.contains { $0.1.contains("unsupported: unknown") })
        #expect(events.contains { $0.1.contains("invalid: unknown") })
        #expect(events.contains { $0.1.contains("unavailable: unknown") })
        #expect(events.contains { $0.0 == .lifecycle && $0.1.contains("Preparation measurement unavailable unavailable:") })
    }

    @Test func stageFlushIsScopedAndDoesNotDuplicateMeasurements() {
        var events: [(SBJAIAudit.Event.Kind, String)] = []
        var index = SBJAuditContentIndex()
        let audit = SBJPreparationAudit(sink: { kind, summary, contents in
            let id = UUID()
            events.append((kind, index.render(summary, contents: contents, eventID: id)))
            return id
        })
        audit.metric("capacity", 4096)
        audit.metric("prompt", 9)
        audit.flush("Model")
        audit.flush("Empty")
        audit.metric("partial", nil)
        audit.flush("Incomplete preparation")
        #expect(events.count == 2)
        #expect(events.first?.1 == "Model:\ncapacity: 4096\nprompt: 9")
        #expect(events.last?.1 == "Incomplete preparation:\npartial: unknown")
    }

    @Test func rejectedBudgetRetainsMeasuredComponentsAndReserve() {
        var events: [(SBJAIAudit.Event.Kind, String)] = []
        var index = SBJAuditContentIndex()
        let audit = SBJPreparationAudit(sink: { kind, summary, contents in
            let id = UUID()
            events.append((kind, index.render(summary, contents: contents, eventID: id)))
            return id
        })
        let policy = SBJCommunicationResourcePolicy(capacity: 4096, promptTokens: 8, configuration: .init(responseReserveTokens: 768))
        let fits = audit.recordBudget(policy: policy, overhead: 4000, bytes: 2000, automatic: false, schema: nil)
        #expect(!fits)
        #expect(events.contains { $0.1.contains("reservedResponseTokens: 768") })
        #expect(events.contains { $0.1.contains("availableContextTokens: 0") })
        #expect(events.contains { $0.1.contains("initialTotalRequiredTokens: 4776") })
        #expect(events.contains { $0.0 == .disclosurePolicy && $0.1.contains("rejected") && $0.1.contains("registrationPlusInitialContext=4000") })
        let unknown = SBJCommunicationResourcePolicy(capacity: nil, promptTokens: nil, configuration: .init())
        #expect(audit.recordBudget(policy: unknown, overhead: nil, bytes: 2000, automatic: false, schema: nil))
        #expect(events.contains { $0.1.contains("availableContextTokens: unknown") })
    }

    @Test func providerRegistrationMeasurementUsesCanonicalContract() async throws {
        let provider = ControlledProvider()
        provider.measuredRegistrationTokens = 912
        let model = SBJModelLifecycle(configuration: .init(model: .provider(provider)))
        var events: [(SBJAIAudit.Event.Kind, String)] = []
        var index = SBJAuditContentIndex()
        let audit = SBJPreparationAudit(sink: { kind, summary, contents in
            let id = UUID()
            events.append((kind, index.render(summary, contents: contents, eventID: id)))
            return id
        })
        let instructions = SBJAIInstructions(context: .init(capabilities: [], domainInstructions: "", enablesNaturalConversation: true, verbosity: .concise,
            knowledgeGuidance: nil, encodingGuidance: nil, strategyGuidance: nil, examples: nil, dataDefinition: nil))
        let registration = SBJAIProviderSessionConfiguration(instructions: instructions.text, tools: [], communication: .autonomous, streamsResponses: true, maximumResponseTokens: 768, maximumGuidedCorrectionAttempts: 2)
        _ = audit.recordRegistration(registration, instructions: instructions, initialContext: nil)
        let count = try await audit.measureRegistration(registration, model: model)
        audit.flush("Native registration")
        #expect(count == 912)
        #expect(provider.registrationMeasurements == 1)
        #expect(provider.sessions.isEmpty)
        #expect(events.first?.1.hasPrefix("Prepared registration candidate") == true)
        #expect(events.last?.1.contains("combinedRegistrationTokens: 912") == true)
    }
}
