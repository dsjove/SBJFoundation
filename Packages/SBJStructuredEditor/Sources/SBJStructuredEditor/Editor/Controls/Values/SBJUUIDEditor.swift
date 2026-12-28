import SBJLocalization
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJUUIDEditor: View {
	let label: String
	@Binding var value: UUID
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@State private var regeneration = UUID()
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { $0.sbjUUID }, format: { $0.uuidString }) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.invalidDecoration(rowStatus.isInvalid || parsed == nil)
#if os(iOS)
					.textInputAutocapitalization(.characters)
#endif
			}
			.id(regeneration)
			SBJSymbolButton(SBJStructuredEditorNomenclature.regenerate, context: label) {
				value = UUID()
				// An explicit replacement discards the text draft.
				regeneration = UUID()
			}
		}
		.accessibilityValue(value.uuidString)
		.onAppear { focusRequest?.claim($isFocused) }
	}
}
#endif
