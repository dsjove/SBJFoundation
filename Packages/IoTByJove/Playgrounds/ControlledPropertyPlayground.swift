#if DEBUG && canImport(SwiftUI) && os(macOS)
import SwiftUI
import SBJLocalization
import IoTByJove

@MainActor
private struct ControlledPropertyPlayground: View {
	@State private var level = TransformedProperty(
		sendControl: { _ in nil },
		transformer: ScaledTransformer<Int8>(10),
		defaultValue: 0
	)

	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			LabeledContent(IoTNomenclature.iotControl.title) {
				Text(level.control, format: .number.precision(.fractionLength(2)))
			}
			Slider(value: $level.control, in: -1...1, step: 0.01)
				.accessibilityLabel(Text(IoTNomenclature.iotControl.title))
			LabeledContent("Encoded command", value: level.encodedControl?.description ?? "None")
			LabeledContent(IoTNomenclature.iotFeedback.title) {
				if level.encodedFeedback == nil {
					Text("No reading").foregroundStyle(.secondary)
				} else {
					Text(level.feedback, format: .number.precision(.fractionLength(2)))
				}
			}
			HStack {
				Button("Return encoded value") {
					level.receiveFeedback(encodedValue: level.encodedControl)
				}
				.disabled(level.encodedControl == nil)
				Button("Simulate zero") { level.receiveFeedback(encodedValue: 0) }
				Button("Reset") { level.reset() }
			}
		}
		.monospacedDigit()
		.padding()
		.frame(width: 420)
	}
}

#Preview("Control and feedback") {
	ControlledPropertyPlayground()
}
#endif
