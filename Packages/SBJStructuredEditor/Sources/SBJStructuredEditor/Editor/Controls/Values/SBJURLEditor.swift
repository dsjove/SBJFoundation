import SBJFileResources
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJURLEditor: View {
	let label: String
	@Binding var value: URL
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { $0.sbjURL }, format: { $0.absoluteString }) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.invalidDecoration(rowStatus.isInvalid || parsed == nil)
#if os(iOS)
					.keyboardType(.URL)
					.textInputAutocapitalization(.never)
#endif
				SBJURLButton(url: parsed.flatMap { $0.scheme != nil ? $0 : nil }, accessibilityLabel: "Open \(label)")
			}
		}
		.accessibilityValue(value.absoluteString)
		.onAppear { focusRequest?.claim($isFocused) }
	}
}
#endif
