import SBJLocalization
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import Foundation
import SwiftUI

struct SBJIntegerEditor: View {
	let label: String
	@Binding var value: Int
	let range: ClosedRange<Int>?
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	@Environment(\.locale) private var locale
	@FocusState private var isFocused: Bool

	var rowStatus: SBJEditorRowStatus = .init()

	var body: some View {
		SBJEditorLabeledField(label: label, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { NumberFormatter.sbjEditing(locale: locale, integral: true).sbjInteger(from: $0, as: Int.self) },
				format: { NumberFormatter.sbjEditing(locale: locale, integral: true).sbjString(from: $0) }) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: label, status: rowStatus)
					.sbjPreferredFieldWidth(SBJNumericFieldSizing.number(
						range: range.map { Double($0.lowerBound)...Double($0.upperBound) }, locale: locale))
					.invalidDecoration(rowStatus.isInvalid || parsed == nil || (range.map { !$0.contains(parsed ?? value) } ?? false))
#if os(iOS)
					.keyboardType(.numbersAndPunctuation)
#endif
			}
			stepper
				.labelsHidden()
				.fixedSize()
				.accessibilityLabel("\(SBJStructuredEditorNomenclature.editorAdjustNumber.title): \(label)")
		}
		.onAppear(perform: claimFocus)
	}

	@ViewBuilder
	private var stepper: some View {
		if let range {
			Stepper("", value: $value, in: range)
		} else {
			Stepper("", value: $value)
		}
	}

	private func claimFocus() {
		focusRequest?.claim($isFocused)
	}
}
#endif
