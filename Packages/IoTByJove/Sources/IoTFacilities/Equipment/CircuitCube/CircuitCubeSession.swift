import Foundation
import IoTByJove
import IoTVendors
import Observation
import SBJStructure
import SBJLocalization

/// The live adapter and output requests for one connection generation.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class CircuitCubeSession {
	public let sessionID = UUID()
	public let cube: CircuitCube
	public let device: BLEDevice
	public let battery: BatteryMonitor
	private static let outputsNomenclature = SBJNomenclature(title: "Outputs", summary: "Live named motor and lighting controls for this connection.")
	public private(set) var outputs: [PowerChannel<BLEUARTOutcome>] = []
	public private(set) var closing = false
	private var valid = true
	@ObservationIgnored private var batteryTask: Task<Void, Never>?

	public var available: Bool {
		valid && !closing && device.connectionState == .connected
	}

	init(
		cube: CircuitCube,
		device: BLEDevice,
		wiring: CircuitCubeWiring
	) {
		self.cube = cube
		self.device = device
		battery = BatteryMonitor {
			let fraction = await cube.battery()
			return fraction.map { $0 * 4.2 }
		}
		outputs = wiring.channels(
			available: { [weak self] in self?.available == true },
			submit: { values, key, completion in
				cube.requestPower(values, dropKey: key, completion: completion)
			}
		)
		observeConnection()
	}

	private func observeConnection() {
		guard valid, !closing else { return }
		let state = withObservationTracking { device.connectionState } onChange: { [weak self] in
			Task { @MainActor in self?.observeConnection() }
		}
		if state == .connected {
			guard batteryTask == nil else { return }
			batteryTask = Task { [weak self] in
				try? await Task.sleep(for: .seconds(1))
				guard !Task.isCancelled, self?.available == true,
					let battery = self?.battery, let cube = self?.cube else { return }
				await battery.refresh()
				// Discover the actual vendor name once per connection, even after
				// app restart or an advertising name that has not yet changed.
				guard !Task.isCancelled, self?.available == true else { return }
				_ = await cube.names.readAPIName()
				while !Task.isCancelled {
					try? await Task.sleep(for: .seconds(30))
					guard !Task.isCancelled, self?.available == true else { return }
					await battery.refresh()
				}
			}
		} else {
			stopBattery()
		}
	}

	private func stopBattery() {
		batteryTask?.cancel()
		batteryTask = nil
		battery.reset()
	}

	@SBJExclude
	public func fullStop() {
		guard available else { return }
		for output in outputs { output.request(0) }
	}

	/// Keep the link alive through the original two-stage stop exchange.
	@SBJExclude
	func beginShutdown() -> Task<Bool, Never>? {
		guard available else { return nil }
		// Enqueue the ordinary zeros synchronously, before the first suspension.
		fullStop()
		closing = true
		stopBattery()
		return Task { @MainActor in
			guard self.valid else { return false }
			let acknowledged = await self.cube.allOff()
			return self.valid && acknowledged
		}
	}

	@SBJExclude
	func invalidate() {
		guard valid else { return }
		valid = false
		stopBattery()
		for output in outputs { output.reset() }
		cube.disconnect()
	}
}

extension CircuitCubeWiring {
	@MainActor
	func channels(
		available: @escaping @MainActor () -> Bool,
		submit: @escaping @MainActor (
			[CircuitCube.Port: Int16],
			String,
			@escaping PowerChannel<BLEUARTOutcome>.Completion
		) -> Void
	) -> [PowerChannel<BLEUARTOutcome>] {
		outputs.map { output in
			PowerChannel<BLEUARTOutcome>(
				nomenclature: output.nomenclature,
				role: output.role,
				allowsCalibration: true,
				available: available
			) { value, completion in
				submit(output.command(value), output.key, completion)
			}
		}
	}
}
