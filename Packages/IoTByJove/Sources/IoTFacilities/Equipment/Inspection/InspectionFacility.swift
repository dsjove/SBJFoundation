import Foundation
import IoTByJove
import SBJStructure

/// Manual connection to a registered service without any vendor command policy.
@MainActor
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class InspectionFacility: BLEFacility {
	public let device: BLEDevice
	@SBJExclude public let connection: FacilityConnection
	@SBJExclude public let icon: FacilityIcon
	public var id: UUID { device.id }
	public var name: String { names.displayName }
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
