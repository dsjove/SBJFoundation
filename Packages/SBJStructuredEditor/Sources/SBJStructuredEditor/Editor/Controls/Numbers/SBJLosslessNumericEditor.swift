import SBJLocalization
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

/// Locale-aware editor for the fixed-width integer types that do not have a
/// dedicated SwiftUI `TextField(value:format:)` specialization in SBJStructure.
///
/// The model remains a normal Swift integer. Locale only affects presentation
/// and parsing at the editor boundary; no localized string is stored.
struct SBJLosslessNumericEditor<Value: FixedWidthInteger & LosslessStringConvertible>: View {
	let label: String
	@Binding var value: Value
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@Environment(\.locale) private var locale
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: parsedValue, format: formatted) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.sbjPreferredFieldWidth(SBJNumericFieldSizing.unboundedInteger)
					.invalidDecoration(rowStatus.isInvalid || parsed == nil)
#if os(iOS)
					.keyboardType(.numbersAndPunctuation)
#endif
			}
		}
		.onAppear { focusRequest?.claim($isFocused) }
	}

	private func parsedValue(_ text: String) -> Value? {
		NumberFormatter.sbjEditing(locale: locale, integral: true).sbjInteger(from: text, as: Value.self)
	}

	private func formatted(_ value: Value) -> String {
		NumberFormatter.sbjEditing(locale: locale, integral: true).sbjString(from: value)
	}
}
#endif
