import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJDoubleEditor: View {
	let label: String
	@Binding var value: Double
	let range: ClosedRange<Double>?
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@Environment(\.locale) private var locale
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { try? FloatingPointFormatStyle<Double>.number.locale(locale).parseStrategy.parse($0) },
				format: { $0.formatted(.number.locale(locale)) }) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.sbjPreferredFieldWidth(SBJNumericFieldSizing.number(range: range, locale: locale))
					.invalidDecoration(rowStatus.isInvalid || parsed == nil || (range.map { !$0.contains(parsed ?? value) } ?? false))
#if os(iOS)
					.keyboardType(.decimalPad)
#endif
			}
		}
		.onAppear(perform: claimFocus)
	}

	private func claimFocus() {
		focusRequest?.claim($isFocused)
	}
}
#endif
