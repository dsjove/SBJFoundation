import IoTVendors
import Foundation
import Observation
import IoTByJove
import SBJStructure
import SBJLocalization

/// Reader and display components share one physical session.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct RFIDStationComponents {
	public let reader: BLERFIDProducer
	public let display: ArduinoDisplay?
}

/// Own the live subscription for exactly one reader connection.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class RFIDStation: BLEFacility, RFIDConsumer, FacilityOperationalReporting {
	public let device: BLEDevice
	public let location: String
	private let locations: RFIDLocations
	public var id: UUID { device.id }
	@SBJExclude public let icon: FacilityIcon
	public var connectionState: ConnectionState { device.connectionState }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var name: String { names.displayName }
	public var autoConnects: Bool { false }
	public var components: RFIDStationComponents? { session.components }
	private var reader: BLERFIDProducer? { components?.reader }
	@ObservationIgnored private weak var downstream: (any RFIDConsumer)?
	private let hasDisplay: Bool
	private let address: DeviceAddress
	@ObservationIgnored private var storedSession: BLEComponentSession<RFIDStationComponents>?
	private var session: BLEComponentSession<RFIDStationComponents> {
		if let storedSession { return storedSession }
		let session = BLEComponentSession(device: device) { [address, hasDisplay, weak self] scope in
			let reader = scope.rfid(at: address)
			if let self { _ = reader.subscribe(self) }
			return RFIDStationComponents(reader: reader, display: hasDisplay ? scope.matrix() : nil)
		}
		storedSession = session
		return session
	}

	@SBJExclude public var connection: FacilityConnection { session.connection }

	public init(
		device: BLEDevice,
		location: String,
		locations: RFIDLocations,
		address: DeviceAddress,
		hasDisplay: Bool = false,
		icon: FacilityIcon = .generic,
		forwardTo consumer: (any RFIDConsumer)? = nil
	) {
		downstream = consumer
		self.device = device
		self.location = location
		self.locations = locations
		self.address = address
		self.hasDisplay = hasDisplay
		self.icon = icon
	}

	@SBJExclude public var operationalStatus: FacilityOperationalStatus {
		guard device.connectionState == .connected, let sample = reader?.currentRFID else { return .init() }
		return .init(sighting: .init(station: id, location: location, sample: sample))
	}

	@SBJExclude
	public func consumeRFID(_ detection: SampledRFIDDetection) {
		guard reader != nil, device.connectionState == .connected else { return }
		locations.record(detection, station: id, location: location)
		downstream?.consumeRFID(detection)
	}
}

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func rfidStation(
		_ service: BLEServiceIdentity,
		address: DeviceAddress,
		locations: RFIDLocations,
		location: @escaping @MainActor (BLEDevice) -> String = { $0.name },
		hasDisplay: Bool = false,
		icon: FacilityIcon = .generic,
		forwardTo consumer: (any RFIDConsumer)? = nil
	) -> Self {
		Self(service) { device in
			[RFIDStation(
				device: device, location: location(device), locations: locations,
				address: address, hasDisplay: hasDisplay, icon: icon, forwardTo: consumer
			)]
		}
	}
}
