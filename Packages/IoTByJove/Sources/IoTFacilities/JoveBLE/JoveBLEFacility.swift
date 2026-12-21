import Foundation
import Observation
import IoTByJove
import IoTVendors
import SBJLocalization

extension BLEWriteResult: DeliveryDescribing {
	public var deliveryDescription: String { presentedValue }
}

@MainActor
@Observable
public final class JoveBLEFacility: BLEFacility, StoppableFacility {
	public let device: BLEDevice
	public var id: UUID { device.id }
	public var icon: FacilityIcon { .joveBLE }
	public var autoConnects: Bool { false }
	public let transmitter: PFBLETransmitter?
	private let hasMotor: Bool
	private let hasLights: Bool
	public private(set) var motor: JoveMotor?
	public private(set) var lighting: JoveLighting?
	public private(set) var outputs: [PowerChannel<BLEWriteResult>] = []
	public private(set) var sessionID = UUID()
	public private(set) var requestedIdlePercent: Double?
	public private(set) var calibrationRevision: UInt64 = 0
	public private(set) var calibrationDelivery: BLEWriteResult?

	/// The firmware calibrates power; never apply the threshold a second time on the host.
	public var idleControl: Double {
		requestedIdlePercent ?? motor?.calibration.reported.map { min(100, Double($0) * 100 / 127) } ?? 0
	}

	@discardableResult
	public func requestIdlePercent(_ percent: Double) -> Bool {
		guard let register = motor?.calibration, canWrite(register.controlAddress),
			percent.isFinite, (0...100).contains(percent) else { return false }
		let encoded = UInt8(percent * 127 / 100)
		if let requestedIdlePercent, UInt8(requestedIdlePercent * 127 / 100) == encoded { return true }
		requestedIdlePercent = percent
		calibrationRevision &+= 1
		let revision = calibrationRevision
		let generation = sessionID
		calibrationDelivery = nil
		register.send(encoded) { [weak self] result in
			guard let self, self.sessionID == generation, self.calibrationRevision == revision else { return }
			self.calibrationDelivery = result
		}
		return true
	}

	@ObservationIgnored public private(set) lazy var connection = FacilityConnection(
		state: { [device] in device.connectionState },
		connect: { [weak self] in self?.open() },
		disconnect: { [weak self] in self?.close() }
	)

	public init(
		device: BLEDevice,
		motor: Bool = true,
		lighting: Bool = true,
		relay: Bool = false
	) {
		self.device = device
		hasMotor = motor
		hasLights = lighting
		transmitter = relay ? PFBLETransmitter(device: device, component: JoveComponent.motion,
			category: JoveCategory.power) : nil
	}

	public func canWrite(_ address: DeviceAddress?) -> Bool {
		guard device.connectionState == .connected, let address else { return false }
		let identity = device.service.characteristic(for: address)
		return device.discoveredCharacteristics.contains {
			$0.identity == identity && !$0.ambiguous &&
				($0.capabilities.contains(.writeWithoutResponse) || $0.capabilities.contains(.write))
		}
	}

	private func open() {
		guard device.connectionState.isDisconnected else { return }
		clear()
		if hasMotor {
			let drive = JoveMotor(device: device)
			motor = drive
			// The controller applies its own idle threshold.
			outputs.append(channel("Motor", .motor(idlePercent: 0), drive.power, scale: 127))
		}
		if hasLights {
			let lights = JoveLighting(device: device)
			lighting = lights
			outputs.append(channel("Lights", .lighting, lights.power, scale: 255))
		}
		device.connect()
	}

	private func channel<T: FixedWidthInteger & IoTSerializable>(
		_ title: String,
		_ role: PowerRole,
		_ register: JoveRegister<T>,
		scale: T
	) -> PowerChannel<BLEWriteResult> {
		let transform = ScaledTransformer<T>(scale)
		let generation = sessionID
		return PowerChannel(nomenclature: .init(title: title), role: role,
			available: { [weak self] in
				guard let self, self.sessionID == generation else { return false }
				return self.canWrite(register.controlAddress)
			},
			feedback: { register.reported.flatMap { transform.decode($0, previous: nil) }.map { $0 * 100 } },
			send: { percent, done in register.send(transform.encode(percent / 100), completion: done) })
	}

	public func fullStop() {
		for output in outputs { output.request(0) }
	}

	private func clear() {
		sessionID = UUID()
		requestedIdlePercent = nil
		calibrationDelivery = nil
		calibrationRevision &+= 1
		motor?.invalidate()
		lighting?.invalidate()
		motor = nil
		lighting = nil
		outputs.removeAll()
	}

	private func close() {
		fullStop()
		clear()
		device.disconnect()
	}
}

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func joveController(
		_ service: BLEServiceIdentity,
		motor: Bool = true,
		lighting: Bool = true,
		relay: Bool = false
	) -> Self {
		Self(service) { device in
			[JoveBLEFacility(device: device, motor: motor, lighting: lighting, relay: relay)]
		}
	}
}
