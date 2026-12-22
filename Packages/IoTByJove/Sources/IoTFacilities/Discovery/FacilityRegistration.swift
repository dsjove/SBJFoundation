import IoTByJove

/// One typed discovery rule. Put specific rules before general ones.
@MainActor
public struct FacilityRegistration<Service: Hashable, Device> {
	public let service: Service
	public let hardwareName: String?
	let matches: @MainActor (Device) -> Bool
	let make: @MainActor (Device) -> [FacilityDefinition]

	public init(
		_ service: Service,
		hardwareName: String? = nil,
		matching matches: @escaping @MainActor (Device) -> Bool = { _ in true },
		@FacilityBuilder make: @escaping @MainActor (Device) -> [FacilityDefinition]
	) {
		self.service = service
		self.hardwareName = hardwareName
		self.matches = matches
		self.make = make
	}
}

public typealias BLEFacilityRegistration = FacilityRegistration<BLEServiceIdentity, BLEDevice>
public typealias BonjourFacilityRegistration = FacilityRegistration<String, MDNSDevice>
