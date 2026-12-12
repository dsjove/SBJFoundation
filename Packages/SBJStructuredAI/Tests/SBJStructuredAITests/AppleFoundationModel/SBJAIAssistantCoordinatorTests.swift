#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import SBJStructure
import FoundationModels
import Testing
@testable import SBJStructuredAI

@Suite("Structured assistant coordinator")
@MainActor
struct SBJAIAssistantCoordinatorTests {
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func publicFactoriesDefaultToJSONSchema() async throws {
        let document = SBJAssistantDocument(id: "test", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let snapshot = try SBJSemanticReadSnapshot(instance: document.content)
        let expected = SBJJSONSchemaStructuralEncoding().completeInstructions(domain: "Test document.", snapshot: snapshot)
        let firstResult = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test document."))
        let first = try #require(firstResult)
        first.printInstructions()
        #expect(first.messages.last?.text == expected)
        let secondResult = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { document }), configuration: .init(languageModel: .native(SystemLanguageModel.default), domainInstructions: "Test document."))
        let second = try #require(secondResult)
        second.printInstructions()
        #expect(second.messages.last?.text == expected)
        let explicitResult = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test document.", structure: .init(encoding: SBJExpandedKeyPathEncoding())))
        let explicit = try #require(explicitResult)
        explicit.printInstructions()
        #expect(explicit.messages.last?.text == SBJExpandedKeyPathEncoding().completeInstructions(domain: "Test document.", snapshot: snapshot))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func operationProtocolIsIndependentOfEditingAuthority() throws {
        let editable = SBJAssistantDocument(id: "test", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: true)
        let readOnly = SBJAssistantDocument(id: "test", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let context = try SBJSemanticReadSnapshot(instance: editable.content)
        let coordinator = SBJAIAssistantCoordinator(document: .init(read: { editable }, commit: { _, _ in }), domainInstructions: "Test document.")
        let readers = ["readValue", "readKeys", "readDescription", "readCollectionState", "findPaths", "discoverStructure", "findMembers"]
        #expect(coordinator.sessionTools(context, document: editable, id: UUID()).descriptors.map(\.name) == readers + ["mutateValue", "mutateCollection"])
        #expect(coordinator.sessionTools(context, document: readOnly, id: UUID()).descriptors.map(\.name) == readers + ["mutateValue", "mutateCollection"])
        let readOnlyAccess = SBJAIAssistantCoordinator(document: .readOnly(read: { editable }), domainInstructions: "Test document.")
        #expect(readOnlyAccess.sessionTools(context, document: editable, id: UUID()).descriptors.map(\.name) == readers + ["mutateValue", "mutateCollection"])
        #expect(coordinator.instructions.contains("Propose edits"))
        #expect(readOnlyAccess.instructions.contains("Propose edits"))
        let readOnlyCoordinator = SBJAIAssistantCoordinator(document: .init(read: { readOnly }, commit: { _, _ in }), domainInstructions: "Test document.")
        #expect(readOnlyCoordinator.instructions.contains("Propose edits"))
        readOnlyCoordinator.printInstructions()
        #expect(readOnlyCoordinator.messages.last?.text == SBJJSONSchemaStructuralEncoding().completeInstructions(domain: "Test document.", snapshot: context))
        coordinator.printInstructions()
        #expect(coordinator.messages.last?.text == SBJJSONSchemaStructuralEncoding().completeInstructions(domain: "Test document.", snapshot: context))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func printInstructionsWithoutNativeSession() throws {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: {
            .init(id: "test", revision: 1, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        }), domainInstructions: "Test document.")
        let context = try SBJSemanticReadSnapshot(instance: SBJStructureSampleModel())
        coordinator.feedback.isEnabled = true
        #expect(coordinator.canPrintInstructions)
        coordinator.printInstructions()
        #expect(coordinator.messages.count == 1)
        #expect(coordinator.messages.last?.speaker == .diagnostic)
        let expected = SBJJSONSchemaStructuralEncoding().completeInstructions(domain: "Test document.", snapshot: context)
        #expect(coordinator.messages.last?.text == expected)
        #expect(coordinator.exportText().contains(expected))
        #expect(coordinator.sessionInstructions == nil)
        #expect(coordinator.frameworkTranscript == nil)
        #expect(coordinator.feedback.events.isEmpty)
        #expect(!coordinator.isResponding)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func instructionsStartWithDomain() {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: { nil }), domainInstructions: "The business domain is Inventory Record.")
        #expect(coordinator.instructions == SBJJSONSchemaStructuralEncoding().baseInstructions(domain: "The business domain is Inventory Record."))
        #expect(coordinator.instructions.contains("readKeys"))
        #expect(coordinator.instructions.contains("nextOffset"))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func rolloverRetainsTwoCompletedTurns() {
        let initial = Transcript.Entry.instructions(.init(segments: [], toolDefinitions: []))
        let first = Transcript.Entry.prompt(.init(segments: []))
        let second = Transcript.Entry.prompt(.init(segments: []))
        let third = Transcript.Entry.prompt(.init(segments: []))
        let failed = Transcript.Entry.prompt(.init(segments: []))
        let answer1 = Transcript.Entry.response(.init(segments: []))
        let answer2 = Transcript.Entry.response(.init(segments: []))
        let answer3 = Transcript.Entry.response(.init(segments: []))
        let original = Transcript(entries: [initial, first, answer1, second, answer2, third, answer3, failed])
        let condensed = SBJAppleAIHistory.condensedTranscript(original)
        #expect(Array(condensed).map(\.id) == [initial, second, answer2, third, answer3].map(\.id))
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func recoveryRequiresRemovableHistory() {
        let initial = Transcript.Entry.instructions(.init(segments: [], toolDefinitions: []))
        let prompt = Transcript.Entry.prompt(.init(segments: []))
        let answer = Transcript.Entry.response(.init(segments: []))
        let fresh = SBJAppleAIHistory.recoveryTranscript(Transcript(entries: [initial]))
        #expect(fresh == nil)
        let failed = SBJAppleAIHistory.recoveryTranscript(Transcript(entries: [initial, prompt]))
        #expect(failed == nil)
        let recovered = SBJAppleAIHistory.recoveryTranscript(Transcript(entries: [initial, prompt, answer]))
        #expect(recovered.map { Array($0).map(\.id) } == [initial.id])
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test("Initial and reset lifecycle requires no inference")
    func initialSessionStateRequiresNoInference() {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: { nil }), domainInstructions: "Test document.")
        #expect(!coordinator.isActive)
        #expect(!coordinator.isResponding)
        #expect(coordinator.frameworkTranscript == nil)
        #expect(coordinator.messages.isEmpty)
        coordinator.activate()
        #expect(coordinator.isActive)
        coordinator.stop()
        #expect(coordinator.messages.isEmpty)
        coordinator.deactivate()
        #expect(!coordinator.isActive)
        coordinator.activate()
        #expect(coordinator.frameworkTranscript == nil)
        #expect(coordinator.messages.isEmpty)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func newSessionClearsConversationWithoutDeactivating() {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: { nil }), domainInstructions: "Test document.")
        coordinator.activate()
        let assistant: any SBJAssistantPresenting = coordinator
        coordinator.printInstructions()
        let previousTurn = assistant.currentTurnID
        assistant.feedback.isEnabled = true
        assistant.feedback.recordCorrection(turnID: previousTurn, revision: -1, category: .wrongField)
        assistant.startNewSession()
        #expect(assistant.isActive)
        #expect(!assistant.isResponding)
        #expect(assistant.messages.isEmpty)
        #expect(assistant.frameworkDiagnostics == [SBJAIBuildIdentity.diagnostic])
        #expect(assistant.frameworkTranscript == nil)
        #expect(coordinator.sessionInstructions == nil)
        #expect(assistant.currentTurnID != previousTurn)
        #expect(assistant.feedback.events.isEmpty)
        #expect(assistant.feedback.isEnabled)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test("An arbitrary root needs no structural conformance and cannot be persisted")
    func inertMutationAPI() {
        struct Root { let name: String }
        var persistCalls = 0
        let coordinator = SBJAIAssistantCoordinator<Root>(document: .init(read: {
            .init(id: "test", revision: 1, content: .init(name: "Test"), isolation: .valueSemantic, allowsEditing: true)
        }, commit: { _, _ in persistCalls += 1 }), domainInstructions: "Test document.")
        coordinator.activate()
        coordinator.approve()
        coordinator.reject()
        coordinator.synchronize()
        #expect(coordinator.pendingProposal == nil)
        #expect(!coordinator.canApprove)
        #expect(!coordinator.isCommitting)
        #expect(persistCalls == 0)
        #expect(coordinator.hasDocument)
        #expect(coordinator.messages.isEmpty)
        coordinator.deactivate()
        coordinator.submit("Hello")
        #expect(!coordinator.isResponding)
        #expect(coordinator.messages.isEmpty)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test("Prewarm does not activate the coordinator or create messages")
    func prewarmIsConversationNeutral() {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .readOnly(read: { nil }), domainInstructions: "Test document.")
        // No real inference, and no model loading in routine unit tests when ready.
        guard SBJAIAvailability.state != .ready else { return }
        coordinator.prewarm()
        coordinator.prewarm()
        #expect(!coordinator.isActive)
        #expect(!coordinator.isResponding)
        #expect(coordinator.messages.isEmpty)
        coordinator.deactivate()
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test("An empty draft or missing document cannot start a turn")
    func submissionGuards() {
        let coordinator = SBJAIAssistantCoordinator<SBJStructureSampleModel>(document: .init(read: { nil }, commit: { _, _ in }), domainInstructions: "Test document.")
        coordinator.activate()
        coordinator.submit("   ")
        coordinator.submit("Hello")
        #expect(!coordinator.isResponding)
        #expect(coordinator.messages.isEmpty)
    }
}
#endif
