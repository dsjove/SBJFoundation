import SwiftUI
import SBJLocalization

extension Double {
	var powerPercentage: String {
		(self / 100).formatted(.percent.precision(.fractionLength(0)))
	}
}

struct PowerControl: View {
	struct Stop {
		let info: SBJNomenclature
		let action: () -> Void
	}

	let info: SBJNomenclature
	private var title: String { info.title }
	@Binding var value: Double
	let range: ClosedRange<Double>
	let stop: Stop

	#if os(watchOS)
	@State private var editing = false
	#endif

	var body: some View {
		VStack {
			#if os(watchOS)
			Button {
				editing = true
			} label: {
				Label("\(title)  \(value.powerPercentage)", systemImage: "digitalcrown.horizontal.press")
					.monospacedDigit()
			}
			.accessibility(info)
			.accessibilityValue(Text(value.powerPercentage))
			.sheet(isPresented: $editing) {
				CrownEditor(title: title, value: $value, range: range, stop: stop)
			}
			#else
			Text("\(title)  \(value.powerPercentage)").monospacedDigit()
			#endif
			#if os(tvOS) || os(watchOS)
			HStack {
				Button {
					value = max(range.lowerBound, value - 5)
				} label: {
					Image(systemName: "minus")
				}
				.accessibilityLabel("Decrease \(title)")
				Button {
					value = min(range.upperBound, value + 5)
				} label: {
					Image(systemName: "plus")
				}
				.accessibilityLabel("Increase \(title)")
			}
			#else
			Slider(value: $value, in: range, step: 1)
				.accessibility(info)
				.accessibilityValue(Text(value.powerPercentage))
			#endif
		}
	}
}

#if os(watchOS)
private struct CrownEditor: View {
	let title: String
	@Binding var value: Double
	let range: ClosedRange<Double>
	let stop: PowerControl.Stop
	@Environment(\.dismiss) private var dismiss
	@FocusState private var focused: Bool

	private var percentage: Binding<Int> {
		Binding(
			get: { Int(value.rounded()) },
			set: { value = Double($0) }
		)
	}

	var body: some View {
		VStack {
			Text(title).font(.headline)
			Text(value.powerPercentage)
				.font(.largeTitle.monospacedDigit())
				.accessibilityLabel(Text(title))
				.accessibilityValue(Text(value.powerPercentage))
				.focusable(true)
				.focused($focused)
				.digitalCrownRotation(
					detent: percentage,
					from: Int(range.lowerBound),
					through: Int(range.upperBound),
					by: 1,
					sensitivity: .high,
					isContinuous: false,
					isHapticFeedbackEnabled: true,
					onChange: { _ in },
					onIdle: {}
				)
			HStack {
				Button(stop.info.title) {
					stop.action()
					dismiss()
				}
				.accessibility(stop.info)
				.tint(.red)
				Button("Done") { dismiss() }
			}
		}
		.onAppear { focused = true }
	}
}
#endif
