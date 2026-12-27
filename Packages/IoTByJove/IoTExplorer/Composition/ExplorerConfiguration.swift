import Foundation
import IoTByJove
import IoTFacilities
import SBJLocalization
import SBJStructure

/// Application-specific wiring, logical grouping and views.
@MainActor
@SBJStructure(structuralEquivalence: false)
final class ExplorerConfiguration: BLEFacilityConfiguration {
	@SBJExclude let repository = FacilityRepository()
	private let storage = ExplorerStorage()
	@SBJExclude let client: BLEClient
	@SBJExclude let system: FacilitySystem
	@SBJExclude var locations: RFIDLocations { storage.locations }

	let cubes: BLEFacilityGroup<CircuitCubeFacility>
	let stations: BLEFacilityGroup<ComponentFacility<StationComponents?>>
	let controllers: BLEFacilityGroup<JoveControllerFacility>
	let inspectors: BLEFacilityGroup<InspectionFacility>

	private static let cubesNomenclature = SBJNomenclature(title: "Cubes", summary: "Discovered Circuit Cube equipment.")
	private static let stationsNomenclature = SBJNomenclature(title: "Stations", summary: "Discovered display, RFID and docking stations.")
	private static let controllersNomenclature = SBJNomenclature(title: "Controllers", summary: "Discovered Jove controllers and their live outputs.")
	private static let inspectorsNomenclature = SBJNomenclature(title: "Inspectors", summary: "Discovered equipment available for Bluetooth inspection.")

	var scanning: Bool { repository.scanning }
	var radioState: BLERadioState { client.radioState }
	private static let scanningNomenclature = IoTNomenclature.iotScanningRequested
	private static let radioStateNomenclature = IoTNomenclature.iotBleRadio

	init() {
		let storage = self.storage
		let repository = self.repository
		let cubes = BLEFacilityGroup<CircuitCubeFacility>(repository: repository, registrations: [
			.explorerCube(storage: storage)
		])
		let stations = BLEFacilityGroup<ComponentFacility<StationComponents?>>(repository: repository, registrations: [
			.explorerStation(storage: storage)
		])
		let controllers = BLEFacilityGroup<JoveControllerFacility>(repository: repository, registrations: [
			.explorerController(BLEServiceIdentity(name: "Jove Express"), motor: true, relay: false),
			.explorerController(BLEServiceIdentity(name: "Christof"), motor: false, relay: true)
		])
		let inspectors = BLEFacilityGroup<InspectionFacility>(repository: repository, registrations: [
			.inspect(BLEServiceIdentity(name: "TJEx"), icon: .joveBLE),
			.inspect(BLEServiceIdentity(standard: .battery)),
			.inspect(BLEServiceIdentity(standard: .deviceInformation))
		])
		self.cubes = cubes
		self.stations = stations
		self.controllers = controllers
		self.inspectors = inspectors
		let scanner = repository.addBLE(
			cubes.registrations + stations.registrations + controllers.registrations + inspectors.registrations,
			prepare: storage.restoreName
		)
		client = scanner
		system = FacilitySystem(
			repository: repository,
			locations: storage.locations,
			radio: { scanner.radioState.presentedValue },
			disclose: { !$0.isSerialNumber }
		)
	}

	func saveReportedName(_ name: String?, device: UUID) { storage.saveReportedName(name, device: device) }

	func save() { storage.saveTags() }
}

typealias ExplorerController = BLEFacilityHost<ExplorerConfiguration>
