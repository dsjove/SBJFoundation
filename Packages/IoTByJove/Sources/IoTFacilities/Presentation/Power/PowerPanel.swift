import IoTByJove
import SwiftUI
import SBJLocalization

/// Gauge display and corner actions are separate from the speed/idle controls.
@MainActor
public struct PowerPanel<Outcome>: View {
	private let disconnect: (() -> Void)?
	private let outputs: [PowerChannel<Outcome>]
	private let control: (PowerChannel<Outcome>) -> Binding<Double>
	private let battery: BatteryMonitor?
	private let icon: FacilityIcon
	private let connectionState: ConnectionState
	private let idleOverride: Binding<Double>?
	private let idleOverrideEnabled: Bool
	private let allOff: () -> Void
	private let canRequest: () -> Bool
	private let stopInfo = SBJNomenclature(title: "All Off")

	public init(
		disconnect: (() -> Void)? = nil,
		outputs: [PowerChannel<Outcome>],
		control: ((PowerChannel<Outcome>) -> Binding<Double>)? = nil,
		battery: BatteryMonitor? = nil,
		icon: FacilityIcon = .generic,
		connectionState: ConnectionState = .connected,
		idleOverride: Binding<Double>? = nil,
		idleOverrideEnabled: Bool = true,
		canRequest: @escaping () -> Bool = { true },
		allOff: @escaping () -> Void
	) {
		self.disconnect = disconnect
		self.outputs = outputs
		self.control = control ?? { output in
			Binding(get: { output.control }, set: { output.control = $0 })
		}
		self.battery = battery
		self.icon = icon
		self.connectionState = connectionState
		self.idleOverride = idleOverride
		self.idleOverrideEnabled = idleOverrideEnabled
		self.allOff = allOff
		self.canRequest = canRequest
	}

	/// Facility-aware panel: all power requests and calibration use host admission.
	public init(
		outputs: [PowerChannel<Outcome>],
		context: FacilityViewContext,
		battery: BatteryMonitor? = nil,
		idleOverride: Binding<Double>? = nil,
		idleOverrideEnabled: Bool = true
	) {
		self.init(
			// The facility shell owns disconnect beside its report action.
			disconnect: nil,
			outputs: outputs,
			control: { context.binding($0) },
			battery: battery,
			icon: context.entry.facility.icon,
			connectionState: context.entry.connectionState,
			idleOverride: idleOverride,
			idleOverrideEnabled: idleOverrideEnabled,
			canRequest: { context.isAvailable },
			allOff: context.allOff
		)
	}

	private func admittedControl(_ output: PowerChannel<Outcome>) -> Binding<Double> {
		let binding = control(output)
		return Binding(get: { binding.wrappedValue }, set: {
			guard canRequest() else { return }
			binding.wrappedValue = $0
		})
	}

	private func requestStop() {
		guard canRequest() else { return }
		allOff()
	}

	private var stop: PowerControl.Stop { .init(info: stopInfo, action: requestStop) }

	private var indicators: GaugeIndicators {
		.init(icon: icon, connectionState: connectionState, battery: battery,
			lightPercent: outputs.filter { $0.role == .lighting }.map(\.requested).max())
	}

	private var motors: [PowerChannel<Outcome>] {
		outputs.filter { $0.role.range.lowerBound < 0 }
	}

	private func idle(_ output: PowerChannel<Outcome>) -> Binding<Double>? {
		guard output.role.range.lowerBound < 0 else { return nil }
		if let idleOverride {
			return Binding(get: { idleOverride.wrappedValue }, set: {
				guard canRequest() else { return }
				idleOverride.wrappedValue = $0
			})
		}
		guard output.allowsCalibration else { return nil }
		return Binding(get: { output.role.idlePercent }, set: {
			guard canRequest() else { return }
			_ = output.setIdlePercent($0)
		})
	}

	public var body: some View {
		VStack(spacing: 6) {
			if motors.isEmpty {
				gaugeRectangle(actions: true) {
					GaugeIndicatorsView(indicators: indicators, size: 240)
						.frame(maxWidth: .infinity, minHeight: 115)
				}
			}
			ForEach(motors) { motor in
				gaugeRectangle(actions: motor.id == motors.first?.id) {
					PowerGauge(value: control(motor).wrappedValue, range: motor.role.range,
						idle: idle(motor)?.wrappedValue ?? motor.role.idlePercent, indicators: indicators)
						.aspectRatio(1, contentMode: .fit)
				}
			}
			ForEach(outputs) { output in
				PowerControl(info: output.nomenclature, value: admittedControl(output),
					range: output.role.range, idle: idle(output),
					speedEnabled: canRequest() && output.isAvailable,
					idleEnabled: canRequest() && (idleOverride.map { _ in idleOverrideEnabled } ?? output.isAvailable),
					stop: stop)
			}
		}
	}

	private func gaugeRectangle<Content: View>(
		actions: Bool, @ViewBuilder content: () -> Content
	) -> some View {
		content()
			.frame(maxWidth: .infinity)
			.overlay(alignment: .topLeading) {
				if actions, let disconnect {
					cornerButton(
						image: Image(symbol: connectionState.symbol),
						info: IoTNomenclature.iotDisconnect,
						action: disconnect
					)
				}
			}
			.overlay(alignment: .topTrailing) {
				if actions && !outputs.isEmpty {
					cornerButton(
						image: Image(systemName: "stop.circle"),
						info: stopInfo,
						action: requestStop
					)
				}
			}
			.frame(maxWidth: dialSize)
			.padding(5)
			.overlay {
				RoundedRectangle(cornerRadius: 12)
					.strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1)
					.allowsHitTesting(false)
			}
	}

	private func cornerButton(
		image: Image,
		info: SBJNomenclature,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			image
				.font(.title2.weight(.semibold))
				.frame(width: cornerButtonSize, height: cornerButtonSize)
				.contentShape(Rectangle())
		}
		.buttonStyle(GaugeCornerButtonStyle())
		.accessibility(info)
	}

	private var cornerButtonSize: CGFloat {
		#if os(tvOS)
		56
		#else
		44
		#endif
	}

	private var dialSize: CGFloat {
		#if os(watchOS)
		150
		#elseif os(tvOS)
		310
		#else
		290
		#endif
	}
}


/// Keep the full corner label interactive and visually separate from the dial.
@MainActor
private struct GaugeCornerButtonStyle: ButtonStyle {
	@Environment(\.isEnabled) private var isEnabled
	@Environment(\.isFocused) private var isFocused

	func makeBody(configuration: Configuration) -> some View {
		let shape = RoundedRectangle(cornerRadius: 10)
		return configuration.label
			.foregroundStyle(.orange)
			.background {
				ZStack {
					shape.fill(.regularMaterial)
					shape.fill(Color.orange.opacity(configuration.isPressed ? 0.30 : (isFocused ? 0.22 : 0.12)))
				}
				.allowsHitTesting(false)
			}
			.overlay {
				shape.strokeBorder(Color.orange.opacity(isFocused ? 1 : 0.55),
					lineWidth: isFocused ? 2 : 1)
					.allowsHitTesting(false)
			}
			.contentShape(Rectangle())
			.opacity(isEnabled ? 1 : 0.45)
	}
}
