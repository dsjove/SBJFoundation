import Foundation
import SBJLocalization
import IoTByJove
import IoTFacilities
import IoTVendors

/// Choose the physical setup here and rebuild. Unlisted ports are unused.
@MainActor
enum CubeSetup {
	static let selected = motorAndLighting

	static let motorAndLighting = MotorAndLighting.outputs

	@OutputProfile
	enum MotorAndLighting {
		static let motor: CubeOutput = .init("motor", title: "Motor", role: .motor(idlePercent: 25), ports: [.a])
		static let lights: CubeOutput = .init("lighting", title: "Lights", role: .lighting, ports: [.b, .c])
	}

	static let independent = Independent.outputs

	@OutputProfile
	enum Independent {
		static let left: CubeOutput = .init("left", title: "Left motor", role: .motor(idlePercent: 25), ports: [.a])
		static let right: CubeOutput = .init("right", title: "Right motor", role: .motor(idlePercent: 25), ports: [.b])
	}

	static let coordinated: [CubeOutput] = [
		.init(
			"drive",
			title: "Drive",
			role: .motor(idlePercent: 25),
			ports: [.a, .b],
			inverted: [.b]
		)
	]

	static let lighting: [CubeOutput] = [
		.init("front", title: "Front", role: .lighting, ports: [.a]),
		.init("rear", title: "Rear", role: .lighting, ports: [.b, .c])
	]
}

@MainActor
final class SampleCatalog {
	let repository = FacilityRepository()
	let client: BLEClient
	let locations: RFIDLocations
	let system: FacilitySystem

	private struct BindingRecord: Codable {
		let device: UUID
		let name: String?
		let tag: Data
		let seen: RFIDLocations.Sighting?
	}
	private static let key = "Explorer.CubeRFID.v1"
	private static let labelKey = "Explorer.ReportedNames.v1"

	func saveReportedName(_ name: String?, device: UUID) {
		var labels = UserDefaults.standard.dictionary(forKey: Self.labelKey) as? [String: String] ?? [:]
		labels[device.uuidString] = DeviceNames.usable(name)
		UserDefaults.standard.set(labels, forKey: Self.labelKey)
	}

	func saveTags() {
		let bindings = locations.assignments.map { device, tag in
			BindingRecord(device: device, name: locations.names[device], tag: tag, seen: locations.lastSeen(device))
		}
		if let data = try? JSONEncoder().encode(bindings) { UserDefaults.standard.set(data, forKey: Self.key) }
	}

	init() {
		let registry = RFIDLocations()
		locations = registry
		if let data = UserDefaults.standard.data(forKey: Self.key),
			let records = try? JSONDecoder().decode([BindingRecord].self, from: data) {
			for record in records {
				do {
					try registry.assign(tag: record.tag, to: record.device, name: record.name)
					if let seen = record.seen, seen.sample.rfid.id == record.tag {
						registry.record(seen.sample, station: seen.station, location: seen.location)
					}
				} catch { continue }
			}
		}
		let wiring: CubeWiring
		do {
			wiring = try CubeWiring(CubeSetup.selected)
		} catch {
			preconditionFailure("Invalid CubeSetup.selected wiring: \(error)")
		}
		let writeOnly = ProcessInfo.processInfo.arguments.contains("-CubeWriteOnlyPower")
		var rules: [BLEFacilityRegistration] = [
			.circuitCube(wiring: wiring, locations: registry, delivery: writeOnly ? .writeOnly : .paced),
			.init(BLEServiceIdentity(
				baseAddress: DeviceAddress(),
				// Fixed namespace of the deployed docking-station firmware.
				identifier: Data([0x54, 0x72, 0x61, 0x69, 0x6E, 0x20, 0x53, 0x74, 0x61, 0x74, 0x69, 0x6F]),
				name: "Docking Station"
			)) { device in
				device.registerCharacteristicNomenclature(
					.init(title: "Dock detection", summary: "0: None; 1: Passive; 2: Charging."),
					for: DeviceAddress(component: JoveComponent.system, category: JoveCategory.power, channel: PropertyChannel.feedback)
				)
				return [RFIDStation(
					device: device, location: device.name, locations: registry,
					address: DeviceAddress(component: JoveComponent.system, category: JoveCategory.address, channel: PropertyChannel.feedback),
					hasDisplay: true, icon: .arduino
				)]
			}
		]
		rules.append(.joveController(BLEServiceIdentity(name: "Jove Express")))
		rules.append(.joveController(BLEServiceIdentity(name: "Christof"), motor: false, relay: true))
		rules.append(.inspect(BLEServiceIdentity(name: "TJEx"), icon: .joveBLE))
		for standard in [BLEStandardService.battery, .deviceInformation] {
			rules.append(.inspect(BLEServiceIdentity(standard: standard)))
		}
		let catalog = FacilityCatalog(rules)
		let scanner = BLEClient(services: catalog.services, hardwareNames: catalog.hardwareNames)
		repository.addScanner(scanner) { device in
			let labels = UserDefaults.standard.dictionary(forKey: Self.labelKey) as? [String: String] ?? [:]
			device.names.reported = labels[device.id.uuidString]
			return catalog.makeFacilities(for: device, service: device.service)
		}
		client = scanner
		system = FacilitySystem(
			repository: repository, locations: registry,
			radio: { scanner.radioState.presentedValue },
			disclose: { !$0.isSerialNumber }
		)
	}
}
