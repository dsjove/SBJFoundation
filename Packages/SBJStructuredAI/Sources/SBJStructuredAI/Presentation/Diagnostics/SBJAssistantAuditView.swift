#if canImport(SwiftUI)
import SwiftUI
import Foundation
import SBJLocalization

@MainActor
public struct SBJAssistantAuditView: View {
    private let audit: SBJAIAudit
    private let vocabulary: SBJAssistantVocabulary
    private let onClose: (@MainActor () -> Void)?
    private let onReset: (@MainActor () -> Void)?
    @State private var confirmsReset = false

    public init(audit: SBJAIAudit, vocabulary: SBJAssistantVocabulary = .init(), onClose: (@MainActor () -> Void)? = nil, onReset: (@MainActor () -> Void)? = nil) {
        self.audit = audit
        self.vocabulary = vocabulary
        self.onClose = onClose
        self.onReset = onReset
    }
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(vocabulary.communicationAudit.title).font(.headline)
                Spacer()
                #if !os(watchOS) && !os(tvOS)
                ShareLink(item: export) { Label(vocabulary.shareAudit).labelStyle(.iconOnly) }
                    .disabled(audit.events.isEmpty)
                    .accessibility(vocabulary.shareAudit)
                #endif
                if onReset != nil {
                    SBJAssistantSymbolButton(vocabulary.newSession) { confirmsReset = true }
                }
                Button(vocabulary.done.title, action: close)
                    .buttonStyle(.bordered)
            }
            .buttonStyle(.borderless)
            .padding()
            Text(vocabulary.auditPrivacy.title).font(.caption).padding(.horizontal)
            List(audit.events) { event in
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.kind.rawValue).font(.caption).bold()
                    Text(event.timestamp, style: .time).font(.caption).foregroundStyle(.secondary)
                    Text(verbatim: event.payload)
                        .font(.system(.caption, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                    #if !os(watchOS) && !os(tvOS)
                        .textSelection(.enabled)
                    #endif
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .listStyle(.plain)
            .scrollIndicators(.visible)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .alert(vocabulary.resetConfirmationTitle.title, isPresented: $confirmsReset) {
            Button(vocabulary.newSession.title, role: .destructive) {
                onReset?()
                close()
            }
            Button(role: .cancel) { } label: { Text(vocabulary.cancel.title) }
        } message: { Text(vocabulary.resetConfirmationMessage.title) }
    }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    private var export: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(audit) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
#endif
