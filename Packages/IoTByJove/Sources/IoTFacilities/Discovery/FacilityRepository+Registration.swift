import IoTByJove

public extension FacilityRepository {
	@discardableResult
	func addBLE(
		_ registrations: [BLEFacilityRegistration],
		presentFacilities: Bool = true,
		prepare: @escaping @MainActor (BLEDevice) -> Void = { _ in },
		@FacilityBuilder fallback: @escaping @MainActor (BLEDevice) -> [FacilityDefinition] = { _ in return [] }
	) -> BLEClient {
		let index = FacilityRegistrationIndex(registrations, fallback: fallback)
		let client = BLEClient(services: index.services, hardwareNames: index.hardwareNames)
		addScanner(client, presentFacilities: presentFacilities) { device in
			prepare(device)
			return index.makeFacilities(for: device, service: device.service)
		}
		return client
	}

	@discardableResult
	func addBonjour(
		_ registrations: [BonjourFacilityRegistration],
		presentFacilities: Bool = true,
		@FacilityBuilder fallback: @escaping @MainActor (MDNSDevice) -> [FacilityDefinition] = { _ in return [] }
	) -> MDNSClient {
		let index = FacilityRegistrationIndex(registrations, fallback: fallback)
		let client = MDNSClient(services: index.services, hardwareNames: index.hardwareNames)
		addScanner(client, presentFacilities: presentFacilities) { index.makeFacilities(for: $0, service: $0.service) }
		return client
	}
}
