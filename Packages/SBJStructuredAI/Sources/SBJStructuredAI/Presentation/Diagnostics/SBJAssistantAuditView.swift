#if canImport(SwiftUI)
import SwiftUI
import Foundation
import SBJLocalization
import SBJHelp
import SBJFileResources
#if !os(watchOS) && !os(tvOS) && (canImport(UIKit) || canImport(AppKit))
import SBJUIVocabulary
#endif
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
	@Environment(\.colorSchemeContrast) private var colorSchemeContrast

	public init(
		audit: SBJAIAudit,
		vocabulary: SBJAssistantVocabulary = .init(),
		onClose: (@MainActor () -> Void)? = nil,
		onReset: (@MainActor () -> Void)? = nil
	) {
		self.audit = audit
		self.vocabulary = vocabulary
		self.onClose = onClose
		self.onReset = onReset
	}

	public var body: some View {
		#if !os(watchOS) && !os(tvOS) && (canImport(UIKit) || canImport(AppKit))
		SBJSharePresentationHost { sharePresenter in
			auditBody(share: SBJShareButton(
				vocabulary.shareAudit,
				presenter: sharePresenter,
				prepare: { SBJSharePayload(export) }
			) {
				Label(vocabulary.shareAudit).labelStyle(.iconOnly)
			}
			.disabled(audit.events.isEmpty))
		}
		#else
		auditBody(share: EmptyView())
		#endif
	}

	private func auditBody<Share: View>(share: Share) -> some View {
		ScrollViewReader { proxy in
			VStack(alignment: .leading, spacing: 0) {
				header(share: share)
					.background(.background)
					.zIndex(1)
				#if !os(watchOS) && !os(tvOS)
				HStack {
					TextField(vocabulary.searchAudit.title, text: $query).textFieldStyle(.roundedBorder)
					SBJAssistantSymbolButton(vocabulary.firstAuditEvent) {
						if let first = vocabulary.auditEvents(audit, matching: query).first { proxy.scrollTo(first.id, anchor: .top) }
					}.disabled(vocabulary.auditEvents(audit, matching: query).isEmpty)
					SBJAssistantSymbolButton(vocabulary.lastAuditEvent) {
						if let last = vocabulary.auditEvents(audit, matching: query).last { proxy.scrollTo(last.id, anchor: .bottom) }
					}.disabled(vocabulary.auditEvents(audit, matching: query).isEmpty)
				}.padding(.horizontal).padding(.bottom, 8)
				#endif
				Divider()
				// Audit payloads can be very tall. Keep scroll interaction inside
				// the viewport, without selectable-text gestures or List row hosts
				// competing with the sheet header's controls.
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 0) {
						let matches = vocabulary.auditEvents(audit, matching: query)
						let timings = audit.rowTimings
						let levels = audit.rowOutlineLevels
						let chatReferences = audit.rowChatReferences
						if matches.isEmpty && !query.isEmpty {
							Text(vocabulary.noSearchResults.title).foregroundStyle(.secondary).padding()
						}
						ForEach(matches) { event in
							let level = levels[event.id] ?? 0
							HStack(alignment: .top, spacing: 0) {
								if level > 0 {
									outlineMarker(level: level)
								}
								VStack(alignment: .leading, spacing: 0) {
									eventRow(event, timing: timings[event.id], chatReferences: chatReferences[event.id] ?? [])
									Divider()
								}
							}
							.id(event.id)
						}
					}
					.padding(.horizontal)
					#if targetEnvironment(macCatalyst)
					// Match the editor's hit-testable surface, including blank
					// space, indentation and gaps between controls.
					.frame(maxWidth: .infinity, alignment: .topLeading)
					.background(Rectangle().fill(.background))
					.contentShape(Rectangle())
					#endif
				}
				.scrollIndicators(.visible)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				#if targetEnvironment(macCatalyst)
				.contentShape(Rectangle())
				#endif
				.clipped()
				.onChange(of: query) { _, _ in
					if let first = vocabulary.auditEvents(audit, matching: query).first { proxy.scrollTo(first.id, anchor: .top) }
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

	private func header<Share: View>(share: Share) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text(vocabulary.communicationAudit.title).font(.headline)
				Spacer()
				HStack {
					share
					#if !os(watchOS) && !os(tvOS)
					SBJHelpButton(
						asset: .assistantAuditHelp,
						auto: false,
						configuration: .assistantAuditHelp(vocabulary: vocabulary),
						showAbout: false)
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

	private static let clockFormatter: DateFormatter = {
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.dateFormat = "HH:mm:ss"
		return formatter
	}()

	private func routeIcon(_ kind: SBJAIAudit.Event.Kind) -> some View {
		let (source, destination) = kind.route
		let from = vocabulary[dynamicMember: "audit.endpoint." + source.rawValue].title
		let to = destination.map { vocabulary[dynamicMember: "audit.endpoint." + $0.rawValue].title }
		return HStack(spacing: 3) {
			Image(symbol: vocabulary[dynamicMember: "audit.endpoint." + source.rawValue].symbol ?? SBJAssistantAuditSymbology[dynamicMember: source.rawValue])
			if let destination {
				Image(symbol: vocabulary[dynamicMember: "audit.direction"].symbol ?? SBJAssistantAuditSymbology.direction)
				Image(symbol: vocabulary[dynamicMember: "audit.endpoint." + destination.rawValue].symbol ?? SBJAssistantAuditSymbology[dynamicMember: destination.rawValue])
			}
		}
		.font(.caption2)
		.foregroundStyle(.secondary)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(Text(verbatim: to.map { from + " → " + $0 } ?? from))
		#if os(macOS)
		.help(to.map { from + " → " + $0 } ?? from)
		#endif
	}

	private func timingText(_ timing: SBJAIAudit.RowTiming) -> some View {
		let label = vocabulary[dynamicMember: "audit.timing." + timing.basis.rawValue].title
		let amount = timing.seconds < 1
			? (timing.seconds * 1_000).formatted(.number.precision(.fractionLength(0))) + " ms"
			: timing.seconds.formatted(.number.precision(.fractionLength(2))) + " s"
		// A plus identifies an event-to-event gap, not execution duration.
		let text = "(" + (timing.basis == .eventGap ? "+" : "") + amount + ")"
		return Text(verbatim: text)
			.font(.caption)
			.monospacedDigit()
			.fixedSize(horizontal: true, vertical: false)
			.accessibilityLabel(Text(verbatim: label + ": " + amount))
			#if os(macOS)
			.help(label)
			#endif
	}

	/// One hierarchy cue per indentation column, outside the row's content.
	private func outlineMarker(level: Int) -> some View {
		HStack(spacing: 0) {
			ForEach(0..<level, id: \.self) { _ in
				Image(symbol: vocabulary[dynamicMember: "audit.outlineBullet"].symbol ?? SBJAssistantAuditSymbology.outlineBullet)
					.font(.system(size: 3))
					.frame(width: 8)
			}
		}
		#if !os(watchOS) && !os(tvOS) && (canImport(UIKit) || canImport(AppKit))
		.foregroundStyle(SBJUIAppearance.hierarchyCueColor(colorSchemeContrast))
		#else
		.foregroundStyle(Color.secondary)
		#endif
		.fixedSize(horizontal: true, vertical: false)
		.padding(.top, 10)
		.accessibilityHidden(true)
		.allowsHitTesting(false)
	}

	private func eventRow(
		_ event: SBJAIAudit.Event,
		timing: SBJAIAudit.RowTiming?,
		chatReferences: [SBJAIAudit.ChatContentReference]
	) -> some View {
		let ranges = event.chatRanges(chatReferences)
		let payload = ranges.isEmpty ? vocabulary.auditPayload(event) : event.payload
		return VStack(alignment: .leading, spacing: 4) {
			HStack(alignment: .top) {
				routeIcon(event.kind)
				Text(verbatim: vocabulary.auditTitle(event)).font(.caption).bold()
				Spacer(minLength: 0)
				#if os(macOS) || (canImport(UIKit) && !os(watchOS) && !os(tvOS))
				Button(action: { copyPayload(event.payload) }) {
					Label(vocabulary.copyAuditPayload).labelStyle(.iconOnly)
				}
				.buttonStyle(.borderless)
				.accessibility(vocabulary.copyAuditPayload)
				#endif
			}
			HStack(spacing: 8) {
				Text(verbatim: Self.clockFormatter.string(from: event.timestamp))
					.font(.caption)
					.monospacedDigit()
					.fixedSize(horizontal: true, vertical: false)
				if let timing { timingText(timing) }
				Text(event.id.uuidString)
					.font(.caption2)
					.lineLimit(1)
					.truncationMode(.middle)
					.frame(maxWidth: .infinity, alignment: .trailing)
			}
			.foregroundStyle(.secondary)
			Text(styledPayload(payload, event: event, chatRanges: ranges))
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

	/// Format only observed chat bodies and the first-line tool identity.
	/// Technical headings, GUID references, arguments and evidence remain plain.
	private func styledPayload(_ payload: String, event: SBJAIAudit.Event,
							   chatRanges: [Range<String.Index>]) -> AttributedString {
		let font = Font.system(.caption, design: .monospaced)
		if event.kind == .progress {
			var result = AttributedString(payload)
			result.font = font.italic()
			return result
		}
		var spans = chatRanges.map { (range: $0, font: font.italic()) }
		if let name = event.toolName, !name.isEmpty {
			let end = payload.firstIndex(of: "\n") ?? payload.endIndex
			let line = payload[..<end]
			// The title always shows the typed name, even when the first line
			// is a reference or other detail without a tool-name token.
			let prefixes = ["Tool: ", "Native tool call: ", "Native tool metadata: ", "Native tool output: "]
			if let prefix = prefixes.first(where: { line.hasPrefix($0 + name) }) {
				let start = line.index(line.startIndex, offsetBy: prefix.count)
				let range = start..<line.index(start, offsetBy: name.count)
				if !spans.contains(where: { $0.range.overlaps(range) }) { spans.append((range, font.bold())) }
			} else if line == name, !spans.contains(where: { $0.range.overlaps(line.startIndex..<line.endIndex) }) {
				spans.append((line.startIndex..<line.endIndex, font.bold()))
			}
		}
		var result = AttributedString()
		var cursor = payload.startIndex
		for span in spans.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
			guard span.range.lowerBound >= cursor else { continue }
			result.append(AttributedString(String(payload[cursor..<span.range.lowerBound])))
			var styled = AttributedString(String(payload[span.range]))
			styled.font = span.font
			result.append(styled)
			cursor = span.range.upperBound
		}
		result.append(AttributedString(String(payload[cursor...])))
		return result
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
