#if canImport(SwiftUI)
import SwiftUI
import Foundation
import SBJLocalization
#if os(macOS)
import AppKit
#elseif canImport(UIKit) && !os(watchOS) && !os(tvOS)
import UIKit
#endif

@MainActor
public struct SBJAssistantAuditView: View {
    private let audit: SBJAIAudit
    private let vocabulary: SBJAssistantVocabulary
    private let onClose: (@MainActor () -> Void)?
    private let onReset: (@MainActor () -> Void)?
    @State private var confirmsReset = false
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    public init(audit: SBJAIAudit, vocabulary: SBJAssistantVocabulary = .init(), onClose: (@MainActor () -> Void)? = nil, onReset: (@MainActor () -> Void)? = nil) {
        self.audit = audit
        self.vocabulary = vocabulary
        self.onClose = onClose
        self.onReset = onReset
    }

    public var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                header
                    .background(.background)
                    .zIndex(1)
                #if !os(watchOS) && !os(tvOS)
                HStack {
                    TextField(vocabulary.searchAudit.title, text: $query).textFieldStyle(.roundedBorder)
                    SBJAssistantSymbolButton(vocabulary.firstAuditEvent) {
                        if let first = audit.matchingEvents(query).first { proxy.scrollTo(first.id, anchor: .top) }
                    }.disabled(audit.matchingEvents(query).isEmpty)
                    SBJAssistantSymbolButton(vocabulary.lastAuditEvent) {
                        if let last = audit.matchingEvents(query).last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }.disabled(audit.matchingEvents(query).isEmpty)
                }.padding(.horizontal).padding(.bottom, 8)
                #endif
                Divider()
                // Audit payloads can be very tall. Keep scroll interaction inside
                // the viewport, without selectable-text gestures or List row hosts
                // competing with the sheet header's controls.
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        let matches = audit.matchingEvents(query)
                        if matches.isEmpty && !query.isEmpty {
                            Text(vocabulary.noSearchResults.title).foregroundStyle(.secondary).padding()
                        }
                        ForEach(matches) { event in
                            eventRow(event).id(event.id)
                            Divider()
                        }
                    }
                    .padding(.horizontal)
                }
                .scrollIndicators(.visible)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
                .onChange(of: query) { _, _ in
                    if let first = audit.matchingEvents(query).first { proxy.scrollTo(first.id, anchor: .top) }
                }
            }
        }
        .alert(vocabulary.resetConfirmationTitle.title, isPresented: $confirmsReset) {
            Button(vocabulary.newSession.title, role: .destructive) {
                onReset?()
                close()
            }
            Button(role: .cancel) { } label: { Text(vocabulary.cancel.title) }
        } message: { Text(vocabulary.resetConfirmationMessage.title) }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(vocabulary.communicationAudit.title).font(.headline)
                Spacer()
                HStack {
                    #if !os(watchOS) && !os(tvOS)
                    ShareLink(item: export) { Label(vocabulary.shareAudit).labelStyle(.iconOnly) }
                        .disabled(audit.events.isEmpty)
                        .accessibility(vocabulary.shareAudit)
                    #endif
                    if onReset != nil {
                        SBJAssistantSymbolButton(vocabulary.newSession) { confirmsReset = true }
                    }
                }
                .buttonStyle(.borderless)
                SBJAssistantSymbolButton(vocabulary.done, action: close)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("SBJAssistantAudit.Done")
                    #if os(macOS) || os(iOS) || os(visionOS)
                    .keyboardShortcut(.cancelAction)
                    #endif
            }
            Text(vocabulary.auditPrivacy.title).font(.caption)
        }
        .padding()
    }

    private func eventRow(_ event: SBJAIAudit.Event) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.kind.rawValue).font(.caption).bold()
                    Text(event.timestamp, style: .time).font(.caption).foregroundStyle(.secondary)
                    Text(event.id.uuidString).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                #if os(macOS) || (canImport(UIKit) && !os(watchOS) && !os(tvOS))
                Button(action: { copyPayload(event.payload) }) {
                    Label(vocabulary.copyAuditPayload).labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .accessibility(vocabulary.copyAuditPayload)
                #endif
            }
            Text(verbatim: event.payload)
                .font(.system(.caption, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
                // Disable any inherited text-selection policy as well.
                #if !os(watchOS) && !os(tvOS)
                .textSelection(.disabled)
                #endif
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }

    #if os(macOS) || (canImport(UIKit) && !os(watchOS) && !os(tvOS))
    private func copyPayload(_ payload: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(payload, forType: .string)
        #else
        UIPasteboard.general.string = payload
        #endif
    }
    #endif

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
