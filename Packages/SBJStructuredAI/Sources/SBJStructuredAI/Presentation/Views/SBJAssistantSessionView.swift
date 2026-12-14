#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization

/// Acquisition and recovery shell for a custom composition. The supplied content
/// shares the retained manager and the standard presentation lifecycle.
@MainActor
public struct SBJAssistantSessionView<Root, Content: View>: View {
    private let session: SBJAssistantSession<Root>
    private let acquire: SBJAssistantSession<Root>.Acquire
    private let content: @MainActor (SBJAssistantViewModel<Root>) -> Content

    public init(session: SBJAssistantSession<Root>, acquire: @escaping SBJAssistantSession<Root>.Acquire,
                @ViewBuilder content: @escaping @MainActor (SBJAssistantViewModel<Root>) -> Content) {
        self.session = session
        self.acquire = acquire
        self.content = content
    }

    public var body: some View {
        Group {
            switch session.state {
            case .idle, .acquiring:
                ProgressView(session.vocabulary.availabilityPreparing.title)
            case .unsupported:
                Text(session.vocabulary.availabilityUnsupported.title).foregroundStyle(.secondary).padding()
            case .failed(let error):
                VStack(spacing: 12) {
                    Text(verbatim: error).foregroundStyle(.secondary)
                    Button(session.vocabulary.retry.title) { session.retry(acquire) }
                        .accessibility(session.vocabulary.retry)
                }.padding()
            case .acquired(let manager):
                content(manager).sbjAssistantLifecycle(viewModel: manager)
            }
        }
        .task(id: ObjectIdentifier(session)) { session.acquire(acquire) }
    }
}
#endif
