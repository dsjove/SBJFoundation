import IoTByJove

/// A service list and its construction rules come from one declaration.
@MainActor
package struct FacilityRegistrationIndex<Service: Hashable, Device> {
	package let services: [Service]
	package let hardwareNames: [Service: String]
	private let rules: [Service: [FacilityRegistration<Service, Device>]]
	private let fallback: @MainActor (Device) -> [FacilityDefinition]

	package init(
		_ registrations: [FacilityRegistration<Service, Device>],
		@FacilityBuilder fallback: @escaping @MainActor (Device) -> [FacilityDefinition] = { _ in return [] }
	) {
		var seen: Set<Service> = []
		services = registrations.map { $0.service }.filter { seen.insert($0).inserted }
		rules = Dictionary(grouping: registrations) { $0.service }
		hardwareNames = registrations.reduce(into: [:]) { names, registration in
			if names[registration.service] == nil { names[registration.service] = registration.hardwareName }
		}
		self.fallback = fallback
	}

	package func makeFacilities(for device: Device, service: Service) -> [FacilityDefinition] {
		guard let rule = rules[service]?.first(where: { $0.matches(device) }) else {
			return fallback(device)
		}
		return rule.make(device)
	}
}
