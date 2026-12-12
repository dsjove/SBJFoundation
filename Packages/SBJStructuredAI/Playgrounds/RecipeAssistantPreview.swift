#if DEBUG && canImport(SwiftUI) && os(macOS)
import Foundation
import SwiftUI
import SBJStructure
import SBJStructuredAI

@MainActor
private final class RecipePlaygroundDocument {
    private var content = SBJStructureSampleModel()
    private var revision = 0

    func read() -> SBJAssistantDocument<SBJStructureSampleModel> {
        .init(id: "recipe-playground", revision: revision, content: content,
              isolation: .valueSemantic, allowsEditing: true)
    }

    func commit(_ candidate: SBJStructureSampleModel,
                expected: SBJAssistantDocument<SBJStructureSampleModel>) throws {
        guard expected.id == read().id, expected.revision == revision else {
            throw CommitError.staleDocument
        }
        content = candidate
        revision += 1
    }

    private enum CommitError: LocalizedError {
        case staleDocument
        var errorDescription: String? { "The recipe has changed since the proposal was prepared." }
    }
}

@MainActor
private struct RecipeAssistantPreview: View {
    @State private var document = RecipePlaygroundDocument()
    @State private var assistant: (any SBJAssistant)?
    @State private var failure: String?

    var body: some View {
        Group {
            if let assistant {
                SBJAssistantView(assistant: assistant, options: .init(
                    hasDiagnostics: true,
                    hasShareDialog: true,
                    hasFeedbackDialog: true,
                    hasResetButton: true
                ))
            } else if let failure {
                Text(failure)
            } else if !SBJAIAvailability.supportsNativeBackend {
                SBJAssistantAvailabilityView(state: SBJAIAvailability.state)
            } else {
                ProgressView("Preparing assistant…")
            }
        }
        .frame(minWidth: 480, minHeight: 600)
        .task {
            if let assistant {
                assistant.activate()
                return
            }
            do {
                let access = SBJAssistantDocumentAccess<SBJStructureSampleModel>(
                    read: { document.read() },
                    commit: { candidate, expected in
                        try document.commit(candidate, expected: expected)
                    }
                )
                let created = try await SBJAIAvailability.makeAssistant(
                    document: access,
                    configuration: .init(
                        domainInstructions: "The business domain is recipe management.",
                        documentName: "Recipe",
                        reasoning: .init(strategy: .guided,
                                         semanticMatching: SBJAILexicalSemanticMatching())
                    )
                )
                guard !Task.isCancelled else { return }
                assistant = created
                created?.activate()
                if created == nil { failure = "The system assistant is unavailable." }
            } catch is CancellationError {
                // The canvas was closed or restarted.
            } catch {
                failure = error.localizedDescription
            }
        }
        .onDisappear { assistant?.deactivate() }
    }
}

#Preview("Recipe Assistant") {
    RecipeAssistantPreview()
}
#endif
