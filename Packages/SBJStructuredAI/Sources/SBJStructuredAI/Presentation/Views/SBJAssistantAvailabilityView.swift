#if canImport(SwiftUI)
import SwiftUI
import SBJLocalization
@MainActor
public struct SBJAssistantAvailabilityView<Root>: View {
    private let viewModel: SBJAssistantViewModel<Root>
    public init(viewModel: SBJAssistantViewModel<Root>) { self.viewModel = viewModel }
    public var body: some View {
        if viewModel.activity == .preparing {
            HStack { ProgressView().controlSize(.small); Text(viewModel.vocabulary.availabilityPreparing.title) }.padding()
        } else if viewModel.preparationFailed && viewModel.availability == .ready {
            Button(viewModel.vocabulary.retry.title) { Task { await viewModel.prepare() } }
                .accessibility(viewModel.vocabulary.retry)
                .disabled(viewModel.activity != .idle)
                .padding()
        } else if viewModel.availability != .ready {
            Text(message).font(.callout).foregroundStyle(.secondary).padding()
        }
    }
    private var message: String {
        switch viewModel.availability {
        case .unsupported: viewModel.vocabulary.availabilityUnsupported.title
        case .disabled: viewModel.vocabulary.availabilityDisabled.title
        case .unavailable: viewModel.vocabulary.availabilityUnknown.title
        case .ready: ""
        }
    }
}
#endif
