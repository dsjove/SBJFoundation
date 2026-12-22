import SwiftUI
import SBJLocalization

extension Double {
	var powerPercentage: String {
		(self / 100).formatted(.percent.precision(.fractionLength(0)))
	}
}

@MainActor
public struct PowerControl: View {
	public init(
		info: SBJNomenclature,
		value: Binding<Double>,
		range: ClosedRange<Double>,
		idle: Binding<Double>? = nil,
		speedEnabled: Bool = true,
		idleEnabled: Bool = true,
		stop: Stop
	) {
		self.info = info
		_value = value
		self.range = range
		self.idle = idle
		self.speedEnabled = speedEnabled
		self.idleEnabled = idleEnabled
		self.stop = stop
	}

	public struct Stop {
		public init(info: SBJNomenclature, action: @escaping () -> Void) {
			self.info = info
			self.action = action
		}

		fileprivate let info: SBJNomenclature
		fileprivate let action: () -> Void
	}

	private let info: SBJNomenclature
	private var title: String { info.title }
	@Binding private var value: Double
	private let range: ClosedRange<Double>
	private let idle: Binding<Double>?
	private let speedEnabled: Bool
	private let idleEnabled: Bool
	private let stop: Stop

	#if os(watchOS)
	@State private var editing = false
	#endif

	private var directional: Bool { range.lowerBound < 0 }

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Label(title, systemImage: directional ? "gearshape.fill" : "lightbulb.fill")
				.font(.subheadline.weight(.semibold))
			VStack(spacing: 2) {
				HStack {
					Text(directional ? "Speed" : "Brightness")
					Spacer()
					Text(value.powerPercentage)
				}.font(.caption).monospacedDigit()
				PowerScrub(info: info, value: $value, range: range)
				#if os(watchOS)
				Button(directional ? "Adjust speed" : "Adjust brightness") { editing = true }
					.sheet(isPresented: $editing) {
						CrownEditor(title: title, value: $value, range: range, idle: idle?.wrappedValue ?? 0, stop: stop)
					}
				#endif
				#if os(tvOS) || os(watchOS)
				HStack {
					Button { value = max(range.lowerBound, value - 5) } label: {
						Image(systemName: "minus")
					}
					.accessibilityLabel("Decrease \(title)")
					Button { value = min(range.upperBound, value + 5) } label: {
						Image(systemName: "plus")
					}
					.accessibilityLabel("Increase \(title)")
				}
				#endif
			}
			.disabled(!speedEnabled)
			if let idle {
				VStack(spacing: 2) {
					HStack {
						Text(OutputStatus.idlePercentNomenclature.title)
						Spacer()
						Text(idle.wrappedValue.powerPercentage)
					}
					.font(.caption).monospacedDigit()
					PowerScrub(info: OutputStatus.idlePercentNomenclature, value: idle, range: 0...100)
					#if os(tvOS) || os(watchOS)
					HStack {
						Button("Idle −") { idle.wrappedValue = max(0, idle.wrappedValue - 1) }
						Button("Idle +") { idle.wrappedValue = min(100, idle.wrappedValue + 1) }
					}
					#endif
				}
				.disabled(!idleEnabled)
			}
		}
		.padding(6)
		.frame(maxWidth: .infinity)
		.background(Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
	}

}

#if os(watchOS)
@MainActor
private struct CrownEditor: View {
	private let title: String
	@Binding private var value: Double
	private let range: ClosedRange<Double>
	private let idle: Double
	private let stop: PowerControl.Stop

	init(
		title: String,
		value: Binding<Double>,
		range: ClosedRange<Double>,
		idle: Double,
		stop: PowerControl.Stop
	) {
		self.title = title
		_value = value
		self.range = range
		self.idle = idle
		self.stop = stop
	}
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
			Group {
				if range.lowerBound < 0 {
					PowerGauge(value: value, range: range, idle: idle, indicators: nil)
						.frame(maxWidth: 108, maxHeight: 108)
				} else {
					Text(value.powerPercentage).font(.title2).monospacedDigit()
				}
			}
				.accessibilityElement(children: .ignore)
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


#Preview("Output power") {
	@Previewable @State var motor = -45.0
	PowerControl(
		info: .init(title: "Motor A"),
		value: $motor,
		range: -100...100,
		idle: .constant(25),
		stop: .init(info: .init(title: "All Off"), action: { motor = 0 })
	)
	.padding()
}
