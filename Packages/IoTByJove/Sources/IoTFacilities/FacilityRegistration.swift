import IoTByJove

/// One typed discovery rule. Put specific rules before general ones.
@MainActor
public struct FacilityRegistration<Service: Hashable, Device> {
	public let service: Service
	public let hardwareName: String?
	let matches: @MainActor (Device) -> Bool
	let make: @MainActor (Device) -> [any Facility]

	public init(
		_ service: Service,
		hardwareName: String? = nil,
		matching matches: @escaping @MainActor (Device) -> Bool = { _ in true },
		make: @escaping @MainActor (Device) -> [any Facility]
	) {
		self.service = service
		self.hardwareName = hardwareName
		self.matches = matches
		self.make = make
	}
}

public typealias BLEFacilityRegistration = FacilityRegistration<BLEServiceIdentity, BLEDevice>
public typealias BonjourFacilityRegistration = FacilityRegistration<String, MDNSDevice>

/// A service list and its construction rules come from one declaration.
@MainActor
public struct FacilityCatalog<Service: Hashable, Device> {
	public let services: [Service]
	public let hardwareNames: [Service: String]
	private let rules: [Service: [FacilityRegistration<Service, Device>]]
	private let fallback: @MainActor (Device) -> [any Facility]

	public init(
		_ registrations: [FacilityRegistration<Service, Device>],
		fallback: @escaping @MainActor (Device) -> [any Facility] = { _ in [] }
	) {
		var seen: Set<Service> = []
		services = registrations.map { $0.service }.filter { seen.insert($0).inserted }
		rules = Dictionary(grouping: registrations) { $0.service }
		hardwareNames = registrations.reduce(into: [:]) { names, registration in
			if names[registration.service] == nil { names[registration.service] = registration.hardwareName }
		}
		self.fallback = fallback
	}

	public func makeFacilities(for device: Device, service: Service) -> [any Facility] {
		guard let rule = rules[service]?.first(where: { $0.matches(device) }) else {
			return fallback(device)
		}
		return rule.make(device)
	}
}

public extension FacilityRepository {
	@discardableResult
	func addBLE(
		_ registrations: [BLEFacilityRegistration],
		fallback: @escaping @MainActor (BLEDevice) -> [any Facility] = { _ in [] }
	) -> BLEClient {
		let catalog = FacilityCatalog(registrations, fallback: fallback)
		let client = BLEClient(services: catalog.services, hardwareNames: catalog.hardwareNames)
		addScanner(client) { catalog.makeFacilities(for: $0, service: $0.service) }
		return client
	}

	@discardableResult
	func addBonjour(
		_ registrations: [BonjourFacilityRegistration],
		fallback: @escaping @MainActor (MDNSDevice) -> [any Facility] = { _ in [] }
	) -> MDNSClient {
		let catalog = FacilityCatalog(registrations, fallback: fallback)
		let client = MDNSClient(services: catalog.services, hardwareNames: catalog.hardwareNames)
		addScanner(client) { catalog.makeFacilities(for: $0, service: $0.service) }
		return client
	}
}
