import Foundation
import IoTByJove
import IoTVendors
import Observation
import SBJStructure
import SBJLocalization

/// One discovery identity, with fresh command and observation state for each connection.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class CircuitCubeFacility: StoppableFacility, BLEFacility, FacilityOperationalReporting, FacilityConnectionControlling, @MainActor SBJProspectiveInvariantCheckable {
    @SBJExclude public var connectionAdmission: ((Bool) -> Bool)?
    @SBJExclude public var connectionRequest: ((Bool) -> Void)?

    private static var connectedNomenclature: SBJNomenclature {
        .init(title: "Connected", summary: "Observed connection state. Set true to connect or false to disconnect through the facility host. A request is not confirmation of connection.")
    }
    public var connected: Bool {
        get { connectionState == .connected }
        set { if connectionAdmission?(newValue) == true { connectionRequest?(newValue) } }
    }

    public func precheck<Value>(_ property: KeyPath<CircuitCubeFacility, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\CircuitCubeFacility.connected as AnyKeyPath), let requested = value as? Bool else {
            throw SBJProspectiveTransactionError.unsupportedValidation
        }
        try validateConnectionRequest(requested, at: path)
    }

	public let device: BLEDevice
	public let wiring: CircuitCubeWiring
	private let locations: RFIDLocations?
	public var lastSeen: RFIDLocations.Sighting? { locations?.lastSeen(id) }
	public var id: UUID { device.id }
	public var name: String { names.displayName }
	@SBJExclude public var icon: FacilityIcon { .circuitCube }
	public var connectionState: ConnectionState { device.connectionState }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var autoConnects: Bool { false }
	public var canOperate: Bool { session?.available == true }

	@SBJExclude
	public func prepareDisconnect() -> Task<Bool, Never>? {
		if let stop = session?.beginShutdown() { return stop }
		// An unavailable established session cannot confirm a physical stop.
		if device.connectionState.isDisconnected { return Task { false } }
		return nil
	}
	public private(set) var session: CircuitCubeSession?
	private let delivery: CircuitCube.PowerDelivery

	@ObservationIgnored private var storedConnection: FacilityConnection?
	@SBJExclude public var connection: FacilityConnection {
		if let storedConnection { return storedConnection }
		let link = FacilityConnection(
			state: { [device] in device.connectionState },
			connect: { [weak self] in self?.open() },
			disconnect: { [weak self] in self?.close() }
		)
		storedConnection = link
		return link
	}

	public init(
		device: BLEDevice,
		wiring: CircuitCubeWiring,
		locations: RFIDLocations? = nil,
		delivery: CircuitCube.PowerDelivery = .paced
	) {
		self.device = device
		self.wiring = wiring
		self.locations = locations
		self.delivery = delivery
	}

	private func open() {
		guard device.connectionState.isDisconnected else { return }
		close()
		let cube = CircuitCube(device: device, powerDelivery: delivery)
		session = CircuitCubeSession(cube: cube, device: device, wiring: wiring)
		cube.connect()
	}

	private func close() {
		session?.invalidate()
		session = nil
	}

	@SBJExclude public var operationalStatus: FacilityOperationalStatus {
		guard let session else { return .init() }
		return .init(
			sessionID: session.sessionID,
			revisions: session.outputs.map(\.requestRevision),
			outputs: session.outputs.map { OutputStatus($0) },
			battery: session.review?.battery,
			canStop: session.available
		)
	}

	@SBJExclude
	public func fullStop() {
		session?.fullStop()
	}
}

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func circuitCube(
		wiring: CircuitCubeWiring,
		locations: RFIDLocations? = nil,
		delivery: CircuitCube.PowerDelivery = .paced
	) -> Self {
		Self(CircuitCube.Service, hardwareName: "Circuit Cube") { device in
			[CircuitCubeFacility(device: device, wiring: wiring, locations: locations, delivery: delivery)]
		}
	}
}
