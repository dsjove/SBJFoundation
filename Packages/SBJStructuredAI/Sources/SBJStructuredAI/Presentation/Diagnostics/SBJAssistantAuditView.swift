#if canImport(SwiftUI)
import SwiftUI
import Foundation
import SBJLocalization

@MainActor
public struct SBJAssistantAuditView: View {
    private let audit: SBJAIAudit
    private let vocabulary: SBJAssistantVocabulary
    public init(audit: SBJAIAudit, vocabulary: SBJAssistantVocabulary = .init()) {
        self.audit = audit
        self.vocabulary = vocabulary
    }
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(vocabulary.communicationAudit.title).font(.headline)
                Spacer()
                #if !os(watchOS) && !os(tvOS)
                ShareLink(item: export) { Label(vocabulary.shareAudit) }
                    .disabled(audit.events.isEmpty)
                #endif
                Button(vocabulary.done.title) { dismiss() }
            }
            .padding()
            Text(vocabulary.auditPrivacy.title).font(.caption).padding(.horizontal)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(audit.events) { event in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.kind.rawValue).font(.caption).bold()
                            Text(event.timestamp, style: .time).font(.caption).foregroundStyle(.secondary)
                            Text(verbatim: event.payload).font(.system(.caption, design: .monospaced))
                            #if !os(watchOS) && !os(tvOS)
                                .textSelection(.enabled)
                            #endif
                        }
                        Divider()
                    }
                }
                .padding()
            }
        }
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
