import SwiftUI
import SBJLocalization

@MainActor
public struct SBJAssistantAvailabilityView: View {
    @Environment(\.assistantVocabulary) private var N
    public let state: SBJAssistantState
    public let providerName: String?
    public let message: String?
    public init(state: SBJAssistantState, providerName: String? = nil, message: String? = nil) {
        self.state = state
        self.providerName = providerName
        self.message = message
    }

    public var body: some View {
        switch state {
        case .ready:
            EmptyView()
        case .unsupported:
            unavailable(N.availabilityUnsupported, identifier: "assistant.availability.unsupported")
        case .disabled:
            unavailable(N.availabilityDisabled, identifier: "assistant.availability.disabled")
        case .preparing:
            VStack(spacing: 12) {
                ProgressView()
                Text(N.availabilityPreparing.title).font(.headline)
                description(N.availabilityPreparing)
            }
            .padding()
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("assistant.availability.preparing")
        case .unknown:
            unavailable(N.availabilityUnknown, identifier: "assistant.availability.unknown")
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
