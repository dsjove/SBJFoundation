import Foundation
import Observation
import IoTByJove
import IoTVendors
import SBJLocalization
import SBJStructure

extension BLEWriteResult: DeliveryDescribing {
	public var deliveryDescription: String { presentedValue }
}

/// The components owned by one connected Jove controller session.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct JoveControllerComponents {
	public let motor: JoveMotor?
	public let lighting: JoveLighting?
	public let outputs: [PowerChannel<BLEWriteResult>]
	private static let outputsNomenclature = SBJNomenclature(title: "Outputs", summary: "Live named motor and lighting controls; power is expressed in percent.")
}

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class JoveControllerFacility: BLEFacility, StoppableFacility, FacilityOperationalReporting, FacilityConnectionControlling, @MainActor SBJProspectiveInvariantCheckable {
    @SBJExclude public var connectionAdmission: ((Bool) -> Bool)?
    @SBJExclude public var connectionRequest: ((Bool) -> Void)?

    private static var connectedNomenclature: SBJNomenclature {
        .init(title: "Connected", summary: "Observed connection state. Set true to connect or false to disconnect through the facility host. A request is not confirmation of connection.")
    }
    public var connected: Bool {
        get { connectionState == .connected }
        set { if connectionAdmission?(newValue) == true { connectionRequest?(newValue) } }
    }

    public func precheck<Value>(_ property: KeyPath<JoveControllerFacility, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\JoveControllerFacility.connected as AnyKeyPath), let requested = value as? Bool else {
            throw SBJProspectiveTransactionError.unsupportedValidation
        }
        try validateConnectionRequest(requested, at: path)
    }

	public let device: BLEDevice
	public var id: UUID { device.id }
	public var name: String { names.displayName }
	@SBJExclude public var icon: FacilityIcon { .joveBLE }
	public var connectionState: ConnectionState { device.connectionState }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var autoConnects: Bool { false }
	public let transmitter: PFBLETransmitter?
	private let hasMotor: Bool
	private let hasLights: Bool
	public var components: JoveControllerComponents? { session.components }
	private var motor: JoveMotor? { components?.motor }
	private var lighting: JoveLighting? { components?.lighting }
	private var outputs: [PowerChannel<BLEWriteResult>] { components?.outputs ?? [] }
	public private(set) var sessionID = UUID()
	public private(set) var requestedIdlePercent: Double?
	public private(set) var calibrationRevision: UInt64 = 0
	public private(set) var calibrationDelivery: BLEWriteResult?

	/// The firmware calibrates power; never apply the threshold a second time on the host.
	public var idleControl: Double {
		requestedIdlePercent ?? motor?.calibration.reported.map { min(100, Double($0) * 100 / 127) } ?? 0
	}

	@discardableResult
	@SBJExclude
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

	@ObservationIgnored private var storedSession: BLEComponentSession<JoveControllerComponents>?
	private var session: BLEComponentSession<JoveControllerComponents> {
		if let storedSession { return storedSession }
		let session = BLEComponentSession(
			device: device,
			make: { [weak self] _ in
				self?.makeComponents() ?? .init(motor: nil, lighting: nil, outputs: [])
			},
			invalidate: { [weak self] components in
				// Preserve the existing zero-before-invalidate sequence. On a
				// disconnected retry, channels reject these requests.
				for output in components.outputs { output.request(0) }
				self?.clearCalibration()
				components.motor?.invalidate()
				components.lighting?.invalidate()
			}
		)
		storedSession = session
		return session
	}

	@SBJExclude public var connection: FacilityConnection { session.connection }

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

	private func canWrite(_ address: DeviceAddress?) -> Bool {
		device.canWrite(address)
	}

	private func makeComponents() -> JoveControllerComponents {
		clearCalibration()
		let motor = hasMotor ? JoveMotor(device: device) : nil
		let lighting = hasLights ? JoveLighting(device: device) : nil
		var outputs: [PowerChannel<BLEWriteResult>] = []
		if let motor {
			// The controller applies its own idle threshold.
			outputs.append(channel("Motor", .motor(idlePercent: 0), motor.power, scale: 127))
		}
		if let lighting {
			outputs.append(channel("Lights", .lighting, lighting.power, scale: 255))
		}
		return .init(motor: motor, lighting: lighting, outputs: outputs)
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

	@SBJExclude public var operationalStatus: FacilityOperationalStatus {
		let status = outputs.map { channel in
			var output = OutputStatus(channel)
			switch channel.role {
			case .motor:
				output.idlePercent = motor?.calibration.reported.map { Double($0) * 100 / 127 }
			case .lighting:
				output.lightCalibrationPercent = lighting?.calibration.reported.map { Double($0) * 100 / 255 }
				output.sensedLightPercent = lighting?.sensed.reported.map { Double($0) * 100 / 255 }
			}
			return output
		}
		return .init(
			sessionID: sessionID,
			revisions: outputs.map(\.requestRevision) + [calibrationRevision],
			outputs: status,
			canStop: outputs.contains { $0.isAvailable }
		)
	}

	@SBJExclude
	public func fullStop() {
		for output in outputs { output.request(0) }
	}

	private func clearCalibration() {
		sessionID = UUID()
		requestedIdlePercent = nil
		calibrationDelivery = nil
		calibrationRevision &+= 1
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
			[JoveControllerFacility(device: device, motor: motor, lighting: lighting, relay: relay)]
		}
	}
}
