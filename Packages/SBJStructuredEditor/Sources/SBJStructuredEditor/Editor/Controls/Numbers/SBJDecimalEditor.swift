import SBJLocalization
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJDecimalEditor: View {
	let label: String
	@Binding var value: Decimal
	let range: ClosedRange<Double>?
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@Environment(\.locale) private var locale
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: parsedDecimal, format: formattedDecimal) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.sbjPreferredFieldWidth(SBJNumericFieldSizing.number(range: range, locale: locale))
					.invalidDecoration(rowStatus.isInvalid || parsed == nil || (range.map { !$0.contains(NSDecimalNumber(decimal: parsed ?? value).doubleValue) } ?? false))
#if os(iOS)
					.keyboardType(.decimalPad)
#endif
			}
		}
		.onAppear { focusRequest?.claim($isFocused) }
	}

	private func parsedDecimal(_ text: String) -> Decimal? {
		NumberFormatter.sbjEditing(locale: locale).sbjDecimal(from: text)
	}

	private func formattedDecimal(_ value: Decimal) -> String {
		NumberFormatter.sbjEditing(locale: locale).sbjString(from: value)
	}
}
#endif
