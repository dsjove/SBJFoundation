import SwiftUI
import SBJLocalization

@MainActor
struct SBJAssistantDiagnosticsView: View {
    let vocabulary: SBJAssistantVocabulary

    let lines: [String]
    let audit: [SBJAssistantAuditTurn]
    let isResponding: Bool
    let canPrintInstructions: Bool
    let printInstructions: () -> Void
    @State private var showsFrameworkDiagnostics = false

    private func diagnosticText(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption2, design: .monospaced))
            .frame(maxWidth: .infinity, alignment: .leading)
#if !os(watchOS) && !os(tvOS)
            .textSelection(.enabled)
#endif
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                showsFrameworkDiagnostics.toggle()
            } label: {
                Label(vocabulary.backendDiagnostics)
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibility(vocabulary.backendDiagnostics)
            if showsFrameworkDiagnostics {
                if canPrintInstructions {
                    Button(action: printInstructions) {
                        Label(vocabulary.printInstructions)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibility(vocabulary.printInstructions)
                }
                if !audit.isEmpty {
                    Text(vocabulary.auditPrivacy.title).font(.caption).foregroundStyle(.secondary)
                    ForEach(Array(audit.enumerated().reversed()), id: \.element.id) { index, turn in
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("\(turn.startedAt.formatted()) · \(turn.provider) · \(turn.strategy) · revision \(turn.documentRevision)")
                                    .font(.caption2).foregroundStyle(.secondary)
                                diagnosticText("Turn: \(turn.id)\n\(turn.build)")
                                DisclosureGroup(vocabulary.auditEvents.title) {
                                    diagnosticText(turn.events.joined(separator: "\n\n"))
                                }
                                DisclosureGroup(vocabulary.auditDetails.title) {
                                    diagnosticText(turn.diagnostics.joined(separator: "\n\n"))
                                }
                                if let transcript = turn.providerTranscript {
                                    DisclosureGroup(vocabulary.backendTranscript.title) { diagnosticText(transcript) }
                                }
                            }
                            .padding(.vertical, 4)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(index + 1). \(turn.expression)").font(.caption).lineLimit(2)
                                Text(turn.status).font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if (audit.isEmpty || isResponding) && !lines.isEmpty {
                    DisclosureGroup(vocabulary.auditCurrent.title) { diagnosticText(lines.joined(separator: "\n\n")) }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
    }
}
