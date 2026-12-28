import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJMultilineTextEditor: View {
	let label: String
	@Binding var value: String
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()
	var presentation: SBJStringPresentationValue = .init()
	var invalid: Bool = false

	var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			if !label.isEmpty {
				SBJEditorFieldName(text: label, isUnknown: labelIsUnknown)
					.accessibilityHidden(true)
			}
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { $0 }, format: { $0 }, submitOnReturn: false) { text, _ in
				TextEditor(text: text)
					.sbjMultilineField(isFocused: $isFocused, minHeight: 84)
					.sbjTextInput(presentation)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.invalidDecoration(rowStatus.isInvalid || invalid)
			}
		}
		.onAppear(perform: claimFocus)
	}

	private func claimFocus() {
		focusRequest?.claim($isFocused)
	}
}
#endif
