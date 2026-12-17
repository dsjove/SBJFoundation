import Foundation
import SwiftUI
import IoTByJove
import IoTVendors
import SBJLocalization

@MainActor
struct ContentView: View {
	@State private var client = BLEClient(services: [CircuitCube.Service])
	@State private var selected: BLEDevice?
	@State private var cube: CircuitCube?
	@State private var motor = 0.0
	@State private var lights = 0.0
	@State private var battery = "—"
	@State private var message = ""
	@State private var closing = false
	@State private var reading = false
	@Environment(\.scenePhase) private var phase

	var body: some View {
		ScrollView {
			VStack(spacing: 18) {
				Text(selected?.name ?? CircuitCube.nomenclature.title).font(.headline)
				if !message.isEmpty {
					Text(message).font(.callout)
				}
				if let selected, let cube {
					if selected.connectionState == .connected {
						CubeControls(
							motor: control(.motor, cube),
							lights: control(.lighting, cube),
							battery: battery,
							readBattery: { readBattery(cube) },
							reading: reading,
							allOff: { zeroOutputs(cube) }
						)
						.disabled(closing)
						CubeNameEditor(cube: cube, device: selected)
							.id(ObjectIdentifier(cube))
							.disabled(closing)
					} else {
						ProgressView(selected.connectionState.presentedValue)
					}
					let action = selected.connectionState == .connected
						? IoTNomenclature.iotDisconnect : IoTNomenclature.iotCancelConnection
					Button(action.title) {
						disconnect(cube)
					}
					.accessibility(action)
					.disabled(closing)
				} else {
					if client.radioState != .ready {
						Text(client.radioState.presentedValue).font(.callout)
					}
					DeviceBrowser(
						devices: client.devices,
						scanning: client.scanning,
						name: { $0.name },
						toggleScan: { client.scanning.toggle() },
						connect: connect
					)
				}
			}
			#if !os(watchOS) && !os(tvOS)
			.buttonStyle(.bordered)
			#endif
			.frame(maxWidth: 620)
			.padding()
			.frame(maxWidth: .infinity)
		}
		.onChange(of: phase, initial: true) { _, phase in
			if phase == .background {
				close()
			} else if phase == .active && selected == nil {
				client.scanning = true
			}
		}
		.onChange(of: selected?.connectionState) { _, state in
			if let state, case .disconnected(let failure) = state, let cube {
				let status = failure?.reason == .connectionLost
					? "\(state.presentedValue). Check the cube’s outputs."
					: state.presentedValue
				finish(cube, status)
			}
		}
		.onDisappear { close() }
	}

	private func close() {
		client.scanning = false
		if let cube { disconnect(cube) }
	}

	private func connect(_ device: BLEDevice) {
		client.scanning = false
		message = ""
		let session = CircuitCube(device: device)
		if ProcessInfo.processInfo.arguments.contains("-CubeWriteOnlyPower") {
			session.powerDelivery = .writeOnly
		}
		selected = device
		cube = session
		session.connect()
	}

	private func readBattery(_ cube: CircuitCube) {
		guard !reading, !closing, self.cube === cube else { return }
		reading = true
		Task {
			guard self.cube === cube, !closing else { return }
			let value = await cube.battery()
			guard self.cube === cube else { return }
			reading = false
			battery = value.map { ($0 * 4.2).formatted(.number.precision(.fractionLength(2))) + " V" } ?? "No response"
		}
	}

	private enum Output: String {
		case motor, lighting
	}

	private func control(_ output: Output, _ cube: CircuitCube) -> Binding<Double> {
		Binding(
			get: { output == .motor ? motor : lights },
			set: { value in
				guard phase == .active, !closing, self.cube === cube,
					selected?.connectionState == .connected else { return }
				message = ""
				request(value, on: output, cube: cube)
			}
		)
	}

	private func request(
		_ percent: Double,
		on output: Output,
		cube: CircuitCube
	) {
		let power = Int16(percent * 255 / 100)
		switch output {
		case .motor:
			motor = percent
			cube.requestPower([.a: abs(percent) < 25 ? 0 : power], dropKey: output.rawValue)
		case .lighting:
			lights = percent
			cube.requestPower([.b: power, .c: power], dropKey: output.rawValue)
		}
	}

	private func zeroOutputs(_ cube: CircuitCube) {
		guard self.cube === cube, !closing, selected?.connectionState == .connected else { return }
		request(0, on: .motor, cube: cube)
		request(0, on: .lighting, cube: cube)
		message = "All off requested. Check the cube."
	}

	private func disconnect(_ cube: CircuitCube) {
		guard self.cube === cube, !closing else { return }
		guard selected?.connectionState == .connected else {
			finish(cube, selected?.connectionState.isDisconnected == true
				? "Disconnected. Check the cube’s outputs." : "Connection cancelled.")
			return
		}
		zeroOutputs(cube)
		closing = true
		// Keep the session open for the existing vendor stop exchange after both keyed zeros.
		Task {
			guard self.cube === cube else { return }
			let acknowledged = await cube.allOff()
			guard self.cube === cube else { return }
			let status = acknowledged ? "Stop acknowledged. Check the cube." : "Stop unconfirmed. Check the cube."
			finish(cube, status)
		}
	}

	private func finish(_ cube: CircuitCube, _ status: String) {
		cube.disconnect()
		selected = nil
		self.cube = nil
		motor = 0
		lights = 0
		battery = "—"
		closing = false
		reading = false
		message = status
		client.scanning = phase == .active
	}
}
