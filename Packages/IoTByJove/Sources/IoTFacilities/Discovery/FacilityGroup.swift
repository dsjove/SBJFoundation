import IoTByJove
import SBJStructure
import SBJLocalization

/// A typed view of the installation's currently discovered facilities.
/// Registration rules and live models are kept together without copying state.
/// Several groups can use one repository and one physical scanner.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct FacilityGroup<Model: Facility, Service: Hashable, Device> {
	private let repository: FacilityRepository
	@SBJExclude public let registrations: [FacilityRegistration<Service, Device>]

	public init(repository: FacilityRepository, registrations: [FacilityRegistration<Service, Device>]) {
		self.repository = repository
		self.registrations = registrations
	}

	private static var facilitiesNomenclature: SBJNomenclature {
		.init(title: "Facilities", summary: "Currently discovered live facilities in this group, addressed by their names.")
	}
	public var facilities: [Model] {
		repository.facilities.compactMap { $0.facility as? Model }
	}
}

public typealias BLEFacilityGroup<Model: Facility> = FacilityGroup<Model, BLEServiceIdentity, BLEDevice>
public typealias BonjourFacilityGroup<Model: Facility> = FacilityGroup<Model, String, MDNSDevice>
