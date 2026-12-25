import Foundation
import IoTByJove
import SBJStructure
import SBJLocalization

/// Manual connection to a registered service without any vendor command policy.
@MainActor
@SBJStructure(structuralEquivalence: false)
public final class InspectionFacility: BLEFacility, FacilityConnectionControlling, @MainActor SBJProspectiveInvariantCheckable {
    @SBJExclude public var connectionAdmission: ((Bool) -> Bool)?
    @SBJExclude public var connectionRequest: ((Bool) -> Void)?

    private static var connectedNomenclature: SBJNomenclature {
        .init(title: "Connected", summary: "Observed connection state. Set true to connect or false to disconnect through the facility host. A request is not confirmation of connection.")
    }
    public var connected: Bool {
        get { connectionState == .connected }
        set { if connectionAdmission?(newValue) == true { connectionRequest?(newValue) } }
    }

    public func precheck<Value>(_ property: KeyPath<InspectionFacility, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\InspectionFacility.connected as AnyKeyPath), let requested = value as? Bool else {
            throw SBJProspectiveTransactionError.unsupportedValidation
        }
        try validateConnectionRequest(requested, at: path)
    }

	public let device: BLEDevice
	@SBJExclude public let connection: FacilityConnection
	@SBJExclude public let icon: FacilityIcon
	public var id: UUID { device.id }
	public var name: String { names.displayName }
	public var connectionState: ConnectionState { device.connectionState }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var autoConnects: Bool { false }

	public init(device: BLEDevice, icon: FacilityIcon = .generic) {
		self.device = device
		self.icon = icon
		connection = FacilityConnection(
			state: { device.connectionState },
			connect: { device.connect() },
			disconnect: { device.disconnect() }
		)
	}
}

public extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	static func inspect(_ service: BLEServiceIdentity, icon: FacilityIcon = .generic) -> Self {
		Self(service) { [InspectionFacility(device: $0, icon: icon)] }
	}
}
