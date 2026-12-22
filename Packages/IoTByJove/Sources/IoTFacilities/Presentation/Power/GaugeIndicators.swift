import SwiftUI
import IoTByJove
import SBJLocalization

/// Presentation values; light power is requested, not a measured lamp output.
public struct GaugeIndicators {
	fileprivate let icon: FacilityIcon
	fileprivate let connectionState: ConnectionState
	fileprivate let battery: BatteryMonitor?
	fileprivate let lightPercent: Double?

	public init(
		icon: FacilityIcon,
		connectionState: ConnectionState,
		battery: BatteryMonitor? = nil,
		lightPercent: Double? = nil
	) {
		self.icon = icon
		self.connectionState = connectionState
		self.battery = battery
		self.lightPercent = lightPercent
	}
}

@MainActor
struct GaugeIndicatorsView: View {
	private let indicators: GaugeIndicators
	private let size: CGFloat

	init(indicators: GaugeIndicators, size: CGFloat) {
		self.indicators = indicators
		self.size = size
	}
	@State private var heartbeat = false
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	private var badgeSize: CGFloat { size * 0.17 }

	var body: some View {
		VStack(spacing: size * 0.015) {
			badge {
				indicators.icon.image.resizable().scaledToFit()
			}
			.accessibilityHidden(true)
			HStack(spacing: size * 0.035) {
				if let battery = indicators.battery {
					badge {
						Image(systemName: batterySymbol(battery.lastVoltage))
							.resizable().scaledToFit()
							.symbolRenderingMode(.palette)
							.foregroundStyle(batteryColor(battery.lastVoltage), Color.black)
					}
					.accessibilityLabel(Text(batteryLabel(battery.lastVoltage)))
				}
				badge {
					ZStack {
						Image(systemName: connectionSymbol)
							.resizable().scaledToFit()
							.foregroundStyle(connectionColor)
						Image(systemName: "heart.fill")
							.resizable().scaledToFit()
							.foregroundStyle(.red)
							.scaleEffect(heartbeat ? 1 : 0)
							.opacity(heartbeat ? 1 : 0)
					}
				}
				.accessibilityLabel(Text(indicators.connectionState.presentedValue))
				if let lights = indicators.lightPercent {
					badge {
						ZStack {
							Image(systemName: "lightbulb.fill")
								.resizable().scaledToFit()
								.foregroundStyle(Color(.displayP3, red: 0.235, green: 0.225, blue: 0.273).opacity(0.79))
							Image(systemName: "lightbulb.fill")
								.resizable().scaledToFit()
								.foregroundStyle(Color(.displayP3, red: 0.951, green: 0.909, blue: 0.279))
								.opacity((lights / 100).clamped(to: 0...1))
						}
					}
					.accessibilityLabel(Text("Requested lights \(lights.powerPercentage)"))
				}
			}
		}
		.task(id: indicators.battery?.successfulReads ?? 0) {
			heartbeat = false
			guard indicators.connectionState == .connected,
				(indicators.battery?.successfulReads ?? 0) > 0, !reduceMotion else { return }
			withAnimation(.easeInOut(duration: 0.25)) { heartbeat = true }
			try? await Task.sleep(for: .milliseconds(500))
			guard !Task.isCancelled else { return }
			withAnimation(.easeInOut(duration: 0.75)) { heartbeat = false }
		}
	}

	private func badge<Content: View>(@ViewBuilder content: () -> Content) -> some View {
		content()
			.padding(badgeSize * 0.19)
			.frame(width: badgeSize, height: badgeSize)
			.background(Color.secondary.opacity(0.12), in: Circle())
	}

	private var connectionSymbol: String {
		if case .connecting = indicators.connectionState { return "rays" }
		return "powerplug"
	}

	private var connectionColor: Color {
		switch indicators.connectionState {
		case .disconnected: Color(white: 0.664)
		case .connecting: Color(red: 0.5, green: 0.606, blue: 0.814)
		case .connected: Color(.displayP3, red: 0.298, green: 0.466, blue: 0.942)
		}
	}

	private func batterySymbol(_ voltage: Double?) -> String {
		guard let volts = voltage else { return "battery.0" }
		switch volts / 4.2 {
		case 0.90...: return "battery.100"
		case 0.60...: return "battery.75"
		case 0.30...: return "battery.50"
		default: return "battery.25"
		}
	}

	private func batteryColor(_ voltage: Double?) -> Color {
		guard let volts = voltage else { return Color(white: 0.664) }
		return volts / 4.2 >= 0.50
			? Color(.displayP3, red: 0.009, green: 0.772, blue: 0)
			: Color(red: 1, green: 0.149, blue: 0)
	}

	private func batteryLabel(_ voltage: Double?) -> String {
		if let volts = voltage { return "Battery \(volts.formatted()) volts" }
		return "Battery reading unavailable"
	}
}
