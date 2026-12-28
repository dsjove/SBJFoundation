import SBJStructure
import SBJUIVocabulary
#if !os(tvOS) && !os(watchOS)
import SwiftUI

/// Edit TimeInterval as a compact, colon-separated duration in configured units.
/// Invalid intermediate text stays visible until valid; the model is unchanged.
struct SBJDurationEditor: View {
	let label: String
	@Binding var value: Double
	let units: ClosedRange<DurationUnit>
	let focusRequest: SBJEditorFocusRequest?
	let labelIsUnknown: Bool
	var rowStatus: SBJEditorRowStatus = .init()
	@FocusState private var isFocused: Bool

	private var unitsLabel: String {
		func abbreviation(_ unit: DurationUnit) -> String {
			switch unit {
			case .milliseconds: "ms"
			case .second: "sec"
			case .minute: "min"
			case .hour: "hr"
			case .day: "day"
			}
		}
		return "\(label) (\(abbreviation(units.lowerBound))...\(abbreviation(units.upperBound)))"
	}

	var body: some View {
		SBJEditorLabeledField(label: unitsLabel, labelIsUnknown: labelIsUnknown) {
			SBJEditorDraftField(value: $value, isFocused: $isFocused,
				parse: { $0.timeInterval(units: units) },
				format: { $0.timestampString(units: units) }) { text, parsed in
				TextField("", text: text)
					.sbjSingleLineField(isFocused: $isFocused)
					.sbjEditorAccessibleControl(label: unitsLabel, status: rowStatus)
					.invalidDecoration(rowStatus.isInvalid || parsed == nil)
#if os(iOS)
					.keyboardType(.numbersAndPunctuation)
#endif
			}
		}
		.onAppear { focusRequest?.claim($isFocused) }
	}
}
#endif
