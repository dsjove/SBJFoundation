import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJDataEditor: View {
	let label: String
	@Binding var value: Data
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@Environment(\.locale) private var locale
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				SBJEditorFieldName(text: label, isUnknown: labelIsUnknown)
					.accessibilityHidden(true)
				Spacer()
				Text(byteCountDescription)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { try? $0.sbjHexData() }, format: { $0.sbjHexFormat() },
				submitOnReturn: false) { text, parsed in
				TextEditor(text: text)
					.font(.system(.body, design: .monospaced))
					.sbjMultilineField(isFocused: $isFocused, minHeight: 90)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.invalidDecoration(rowStatus.isInvalid || parsed == nil)
				if parsed == nil, let errorMessage = parseError(text.wrappedValue) {
					Text(errorMessage)
						.font(.caption)
						.foregroundStyle(SBJUIAppearance.invalidColor)
				}
			}
		}
		.accessibilityValue(byteCountDescription)
		.onAppear { focusRequest?.claim($isFocused) }
	}

	private func parseError(_ text: String) -> String? {
		do { _ = try text.sbjHexData(); return nil }
		catch { return error.localizedDescription }
	}

	private var byteCountDescription: String {
		let count = value.count.formatted(.number.locale(locale))
		// Format the count for the current locale; the unit uses singular or plural wording.
		return value.count == 1 ? "\(count) byte" : "\(count) bytes"
	}
}
#endif
