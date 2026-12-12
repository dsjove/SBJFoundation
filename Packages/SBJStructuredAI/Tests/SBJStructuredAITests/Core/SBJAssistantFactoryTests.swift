import Foundation
import Testing
import SBJStructuredAI
import SBJStructure
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
#endif

@Suite("Public assistant factory")
@MainActor
struct SBJAssistantFactoryTests {
    @Test func configurationDefaultsAndIndependentOverrides() {
        let defaults = SBJAIConfiguration(domainInstructions: "Host policy.")
        #expect(defaults.domainInstructions == "Host policy.")
        #expect(defaults.documentName == "document")
        #expect(defaults.structure.traversalOptions == .all)
        #expect(defaults.structure.encoding is SBJJSONSchemaStructuralEncoding)
        #expect(defaults.reasoning.semanticMatching.name == SBJAIHybridSemanticMatching.standard.name)
        if case .autonomousTools = defaults.reasoning.strategy {} else {
            Issue.record("Default reasoning must remain autonomous")
        }
        if case .system = defaults.languageModel {} else { Issue.record("Expected system model") }
        let custom = SBJAIConfiguration(languageModel: .noAI, domainInstructions: "Host policy.", documentName: "Character",
            structure: .init(traversalOptions: .editor, encoding: SBJExpandedKeyPathEncoding()),
            reasoning: .init(strategy: .guided, semanticMatching: SBJAILexicalSemanticMatching()))
        #expect(!custom.languageModel.enabled)
        #expect(custom.documentName == "Character")
        #expect(custom.structure.traversalOptions == .editor)
        #expect(custom.structure.encoding is SBJExpandedKeyPathEncoding)
        #expect(custom.reasoning.semanticMatching is SBJAILexicalSemanticMatching)
        if case .guided = custom.reasoning.strategy {} else { Issue.record("Expected guided") }
        #expect(defaults.documentName == "document")
        #expect(defaults.structure.traversalOptions == .all)
        #expect(defaults.structure.encoding is SBJJSONSchemaStructuralEncoding)
        let callbacks = SBJAICallbacks()
        #expect(callbacks.diagnostic == nil)
        #expect(callbacks.displayError("unchanged") == "unchanged")
    }

    @Test func factoryRespectsRuntimeAvailability() async throws {
        var reads = 0
        let assistant = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: {
            reads += 1
            return nil as SBJAssistantDocument<SBJStructureSampleModel>?
        }), configuration: .init(domainInstructions: "Test document."))
        #expect(reads == 0)
        #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
        if #available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *) {
            let instance = try #require(assistant)
            #expect(!instance.isActive)
            #expect(!instance.isResponding)
            #expect(instance.messages.isEmpty)
            return
        }
        #endif
        #expect(assistant == nil)
    }

    @Test func noAIIsHiddenAndDoesNotCreateAssistant() async throws {
        #expect(!SBJLanguageModelSelection.noAI.enabled)
        #expect(SBJAIAvailability.state(for: .noAI) == .unsupported)
        #expect(!SBJAIAvailability.isVisible(for: .noAI))
        var reads = 0
        let assistant = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: {
            reads += 1
            return nil as SBJAssistantDocument<SBJStructureSampleModel>?
        }), configuration: .init(languageModel: .noAI, domainInstructions: "Test document."))
        #expect(assistant == nil)
        #expect(reads == 0)
    }

    @Test func explicitSelectionsRespectUnsupportedRuntime() async throws {
        guard !SBJAIAvailability.supportsNativeBackend else { return }
        let models: [SBJLanguageModelSelection] = [.noAI, .system, .privateCloudCompute, .url(FileManager.default.temporaryDirectory)]
        for model in models {
            #expect(SBJAIAvailability.state(for: model) == .unsupported)
            #expect(!SBJAIAvailability.isVisible(for: model))
            var reads = 0
            let assistant = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: {
                reads += 1
                return nil as SBJAssistantDocument<SBJStructureSampleModel>?
            }), configuration: .init(languageModel: model, domainInstructions: "Test document."))
            #expect(assistant == nil)
            #expect(reads == 0)
        }
    }

    #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func explicitSystemModelUsesNativeAvailability() async throws {
        let model = SBJLanguageModelSelection.native(SystemLanguageModel.default, availability: { .unknown })
        #expect(SBJAIAvailability.state(for: model) == SBJAIAvailability.state)
        #expect(SBJAIAvailability.isVisible(for: model) == SBJAIAvailability.isVisible)
        let result = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { nil as SBJAssistantDocument<SBJStructureSampleModel>? }), configuration: .init(languageModel: model, domainInstructions: "Test document."))
        let assistant = try #require(result)
        #expect(assistant.availabilityState == SBJAIAvailability.state)
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func urlLoadingThrowsUntilLinked() async throws {
        let url = FileManager.default.temporaryDirectory
        #expect(SBJAIAvailability.state(for: .url(url)) == .unknown)
        do {
            _ = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { nil as SBJAssistantDocument<SBJStructureSampleModel>? }), configuration: .init(languageModel: .url(url), domainInstructions: "Test document."))
            Issue.record("URL loading should throw until CoreAI is linked")
        } catch SBJLanguageModelLoadError.coreAILoaderUnavailable(let actual) {
            #expect(actual == url)
        } catch { Issue.record("Unexpected error: \(error)") }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    @Test func hostLifecycleAndFeedbackUseOnlyPublicProtocols() async throws {
        var document: SBJAssistantDocument<SBJStructureSampleModel>? = .init(id: "test", revision: 3, content: SBJStructureSampleModel(), isolation: .valueSemantic, allowsEditing: false)
        let result = try await SBJAIAvailability.makeAssistant(document: .readOnly(read: { document }), configuration: .init(domainInstructions: "Test document."), callbacks: .init(displayError: { "Host: " + $0 }))
        let assistant = try #require(result)
        #expect(assistant.hasDocument)
        #expect(assistant.feedbackRevision == 3)
        #expect(assistant.displayError("error") == "Host: error")
        assistant.feedback.isEnabled = true
        assistant.activate()
        #expect(assistant.isActive)
        document = nil
        assistant.synchronize()
        #expect(!assistant.hasDocument)
        #expect(assistant.feedbackRevision == -1)
        assistant.submit("Read")
        #expect(assistant.messages.isEmpty)
        assistant.deactivate()
        #expect(!assistant.isActive)
    }
    #endif
}
