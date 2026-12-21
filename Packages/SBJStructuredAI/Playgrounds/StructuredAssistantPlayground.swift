#if DEBUG && canImport(SwiftUI) && os(macOS)
import Foundation
import Observation
import SwiftUI
import SBJStructure
import SBJLocalization
import SBJStructuredAI
import SBJStructuredSemantics

/// A separate consumer of the public API. No domain-specific code enters the bridge.
@MainActor
private struct StructuredAssistantPlayground: View {
    private enum Access: String, CaseIterable, Identifiable {
        case typeOnly, resolution, readOnly, reviewMutations, automaticMutations
        var id: Self { self }
    }
    private enum Communication: String, CaseIterable, Identifiable {
        case autonomous, guided
        var id: Self { self }
        var policy: SBJAICommunication { self == .autonomous ? .autonomous : .guided }
    }
    private enum Breadth: String, CaseIterable, Identifiable {
        case automatic, dataDefinition, discovery, outline, catalog, complete
        var id: Self { self }
        func policy(depth: Int, vocabulary: SBJDataDefinitionOptions, nomenclature: SBJAINomenclatureDisclosure) -> SBJAIKnowledgeIntegration.InitialDisclosure {
            switch self {
            case .automatic: .vocabularyPreferred(options: vocabulary)
            case .dataDefinition: .vocabulary(options: vocabulary)
            case .discovery: .discovery
            case .outline: .outline(depth: depth, nomenclature: nomenclature)
            case .catalog: .catalog(nomenclature: nomenclature)
            case .complete: .complete(nomenclature: nomenclature)
            }
        }
    }
    private enum Meaning: String, CaseIterable, Identifiable {
        case automatic, onDemand, essential, complete
        var id: Self { self }
        var policy: SBJAINomenclatureDisclosure {
            switch self { case .automatic: .automatic; case .onDemand: .onDemand; case .essential: .essential; case .complete: .complete }
        }
    }
    @Observable fileprivate final class LiveDocument {
        var content = SBJStructureSampleModel()
        var revision = 1
    }
    @State private var document = LiveDocument()
    @State private var access: Access = .resolution
    @State private var communication: Communication = .autonomous
    @State private var breadth: Breadth = .dataDefinition
    @State private var meaning: Meaning = .essential
    @State private var depth = 1
    @State private var anchors = false
    @State private var definitionAliases = true
    @State private var definitionSummary = false
    @State private var definitionDescription = false
    @State private var definitionStructural = false
    @State private var viewModel: SBJAssistantViewModel<SBJStructureSampleModel>?
    @State private var showingAudit = false
    private let examples = ["Resolve the path for recipe servings.", "Resolve the path for an ingredient quantity.", "Find all paths with the key Name.", "Describe the ingredient collection."]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("Access", selection: $access) { ForEach(Access.allCases) { Text($0.rawValue).tag($0) } }
                Picker("Communication", selection: $communication) { ForEach(Communication.allCases) { Text($0.rawValue).tag($0) } }
                Button("Start new session", action: start)
            }
            HStack {
                Picker("Initial knowledge", selection: $breadth) { ForEach(Breadth.allCases) { Text($0.rawValue).tag($0) } }
                if breadth == .outline { Stepper("Depth: \(depth)", value: $depth, in: 1...8) }
                if breadth == .outline || breadth == .catalog || breadth == .complete {
                    Picker("Nomenclature", selection: $meaning) { ForEach(Meaning.allCases) { Text($0.rawValue).tag($0) } }
                }
                Toggle("YAML anchors", isOn: $anchors)
            }
            if breadth == .automatic || breadth == .dataDefinition {
                HStack {
                    Toggle("Aliases", isOn: $definitionAliases)
                    Toggle("Summary", isOn: $definitionSummary)
                    Toggle("Description", isOn: $definitionDescription)
                    Toggle("Structural", isOn: $definitionStructural)
                }
            }
            Text("Settings apply when starting a new session. Mutation modes permit document changes with review or automatic authorization.")
                .font(.caption).foregroundStyle(.secondary)
            if let viewModel {
                HStack {
                    Menu("Sample questions") {
                        ForEach(examples, id: \.self) { question in Button(question) { viewModel.draft = question } }
                    }
                    Spacer()
                    Button("Inspect communication") { showingAudit.toggle() }
                }
                Button("Simulate external document edit") {
                    document.content = SBJStructureSampleModel()
                    document.revision += 1
                    viewModel.synchronize()
                }
                Text("Live servings: \(document.content.servings) · revision \(document.revision)")
                metrics(for: viewModel.assistant.audit())
                Divider()
                VStack(spacing: 0) {
                    SBJAssistantTranscriptView(viewModel: viewModel)
                    SBJAssistantMutationReviewView(viewModel: viewModel)
                    SBJAssistantAvailabilityView(viewModel: viewModel)
                    Divider()
                    HStack(spacing: 10) {
                        SBJAssistantActionView(.speech, viewModel: viewModel)
                        SBJAssistantActionView(.cancelDictation, viewModel: viewModel)
                        SBJAssistantActionView(.feedback, viewModel: viewModel)
                        SBJAssistantPromptField(viewModel: viewModel)
                        SBJAssistantSendButton(viewModel: viewModel)
                    }.padding()
                    HStack {
                        SBJAssistantActionView(.audit, viewModel: viewModel)
                        SBJAssistantActionView(.share, viewModel: viewModel)
                        Spacer()
                        SBJAssistantActionView(.reset, viewModel: viewModel)
                    }.padding(.horizontal)
                }
                .sbjAssistantLifecycle(viewModel: viewModel)
                if showingAudit { auditPanel(viewModel.assistant.audit()) }
            } else {
                Spacer()
                Text("Start a session to connect Apple's model to the shared recipe sample.")
                Spacer()
            }
        }
        .padding()
        .frame(minWidth: 860, minHeight: 680)
        .onAppear { if viewModel == nil { start() } }
        .onDisappear { viewModel?.stop() }
    }

    private func start() {
        viewModel?.stop()
        let host: SBJAIHost<SBJStructureSampleModel>
        if access == .typeOnly { host = .init(type: SBJStructureSampleModel.self) }
        else {
            let live = LiveDocument()
            document = live
            let editable = access == .reviewMutations || access == .automaticMutations
            let policy: SBJStructuralMutationAuthorization = access == .automaticMutations ? .automatic : .review
            if access == .readOnly || access == .resolution {
                host = .init(read: { .init(id: "shared-recipe", revision: live.revision, content: live.content) })
            } else {
                let commit: SBJAIHost<SBJStructureSampleModel>.Commit?
                if editable {
                    commit = { @MainActor (candidate: SBJStructureSampleModel, expected: SBJStructuralDocument<SBJStructureSampleModel>) throws -> Void in
                        guard expected.id == "shared-recipe", expected.revision == live.revision else { throw SBJAIError.operationInProgress }
                        live.content = candidate
                        live.revision += 1
                    }
                } else {
                    commit = nil
                }
                host = .init(read: { .init(id: "shared-recipe", revision: live.revision, content: live.content,
                                           isolation: .valueSemantic, allowsEditing: editable) },
                             commit: commit,
                             mutationAuthorization: { _ in editable ? policy : .prohibited })
            }
        }
        let vocabulary = SBJDataDefinitionOptions(aliases: definitionAliases, summary: definitionSummary, description: definitionDescription, structural: definitionStructural)
        let disclosure = breadth.policy(depth: depth, vocabulary: vocabulary, nomenclature: meaning.policy)
        let scope: SBJAIToolScope = access == .typeOnly || access == .resolution ? .resolution : access == .readOnly ? .readOnly : .full
        let configuration = SBJAIConfiguration(communication: communication.policy,
                                               knowledgeIntegration: .init(initialDisclosure: disclosure), encoding: .yaml(anchors: anchors), toolScope: scope)
        viewModel = .init(assistant: .init(host: host, configuration: configuration),
                          options: .init(hasSpeechToggle: true, hasMicrophoneToggle: true, hasDiagnostics: true, hasShareDialog: true, hasFeedbackDialog: true, hasResetButton: true))
        showingAudit = false
    }

    private func metrics(for audit: SBJAIAudit) -> some View {
        let events = audit.events
        let resource = events.filter { $0.kind == .resourceMeasurement }
        let lastInput = resource.last { $0.payload.hasPrefix("nativeInputTokens:") }?.payload ?? "nativeInputTokens: unknown"
        let lastOutput = resource.last { $0.payload.hasPrefix("nativeOutputTokens:") }?.payload ?? "nativeOutputTokens: unknown"
        let capacity = resource.last { $0.payload.hasPrefix("contextCapacity:") }?.payload ?? "contextCapacity: unknown"
        return VStack(alignment: .leading, spacing: 2) {
            Text("Tool calls: \(events.filter { $0.kind == .toolRequest }.count) · Actor exchanges: \(events.filter { $0.kind == .actorRequest }.count)")
            Text("\(capacity) · \(lastInput) · \(lastOutput)")
            if let policy = events.last(where: { $0.kind == .disclosurePolicy }) { Text(verbatim: policy.payload) }
        }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
    }

    private func auditPanel(_ audit: SBJAIAudit) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading) {
                ForEach(audit.events) { event in
                    Text(event.kind.rawValue).font(.caption.bold())
                    Text(verbatim: event.payload).font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                    Divider()
                }
            }
        }.frame(maxHeight: 240)
    }
}

#Preview("Structured Assistant") { StructuredAssistantPlayground() }
#endif
