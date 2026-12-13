import SwiftUI
import SBJLocalization

@MainActor
public struct SBJAssistantAvailabilityView: View {

    private let vocabulary: SBJAssistantVocabulary
    public let state: SBJAssistantState
    public let providerName: String?
    public let message: String?
    public init(state: SBJAssistantState, providerName: String? = nil, message: String? = nil, vocabulary: SBJAssistantVocabulary = .init()) {
        self.vocabulary = vocabulary
        self.state = state
        self.providerName = providerName
        self.message = message
    }

    public var body: some View {
        switch state {
        case .ready:
            EmptyView()
        case .unsupported:
            unavailable(vocabulary.availabilityUnsupported, identifier: "assistant.availability.unsupported")
        case .disabled:
            unavailable(vocabulary.availabilityDisabled, identifier: "assistant.availability.disabled")
        case .preparing:
            VStack(spacing: 12) {
                ProgressView()
                Text(vocabulary.availabilityPreparing.title).font(.headline)
                description(vocabulary.availabilityPreparing)
            }
            .padding()
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("assistant.availability.preparing")
        case .unknown:
            unavailable(vocabulary.availabilityUnknown, identifier: "assistant.availability.unknown")
        }
    }

    private func unavailable(_ info: SBJNomenclature, identifier: String) -> some View {
        ContentUnavailableView {
            Label(info)
        } description: {
            description(info)
        }
        .accessibilityIdentifier(identifier)
    }

    private func description(_ info: SBJNomenclature) -> some View {
        VStack(spacing: 4) {
            if let providerName { Text(providerName) }
            Text(message ?? info.summary ?? "")
        }
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
}
