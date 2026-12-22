import Foundation
import Observation
import XCTest
import SwiftUI
import IoTByJove
import IoTVendors
@testable import IoTFacilities

@MainActor
@Observable
private final class CompositionScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}

@MainActor
final class FacilityCompositionTests: XCTestCase {
	private struct DisplayAndReader {
		let display: InspectionFacility
		let reader: RFIDStation
	}

	func testPresentationFollowsTheDiscoveredFacility() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Cube")
		scanner.devices = [device]
		let wiring = try CircuitCubeWiring([
			.init("motor", title: "Motor", role: .motor(idlePercent: 10), ports: [.a])
		])
		let model = CircuitCubeFacility(device: device, wiring: wiring, locations: nil, delivery: .paced)
		var rendered: CircuitCubeFacility?
		func controls(_ facility: CircuitCubeFacility) -> Text {
			rendered = facility
			return Text(facility.name)
		}
		repository.addScanner(scanner) { _ in
			model.presented { facility, _ in
				controls(facility)
			}
		}
		let entry = try XCTUnwrap(repository.facilities.first)
		XCTAssertTrue((entry.facility as? CircuitCubeFacility) === model)
		XCTAssertNil(rendered)
		let presentation = try XCTUnwrap(entry.presentation)
		_ = presentation.controls(.init(
			entry: entry,
			repository: repository,
			disconnect: {},
			canRequest: { false }
		))
		XCTAssertTrue(rendered === model)
		repository.shutdown()
	}

	func testLivePresentationUsesCurrentGenerationAndRetiresComponentsOnFinalRelease() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Display")
		scanner.devices = [device]
		let firstID = UUID(), secondID = UUID()
		var events: [String] = []
		let session = BLEComponentSession(device: device) { scope in
			scope.onRelease { events.append("first") }
			let matrix = scope.matrix()
			scope.onRelease { events.append("last") }
			return matrix
		}
		var rendered: ArduinoDisplay?
		func controls(_ matrix: ArduinoDisplay) -> Text {
			rendered = matrix
			return Text("Display")
		}
		repository.addScanner(scanner) { _ in
			session.facility(id: firstID, title: "Editor", icon: .arduino, components: \.self)
				.presentedComponents { matrix, _ in controls(matrix) }
			session.facility(id: secondID, title: "Reader", icon: .arduino, components: \.self)
		}
		let editor = try XCTUnwrap(repository.facilities.first { $0.id.facility == firstID })
		let reader = try XCTUnwrap(repository.facilities.first { $0.id.facility == secondID })
		let model = try XCTUnwrap(editor.facility as? ComponentFacility<ArduinoDisplay?>)
		let context = FacilityViewContext(
			entry: editor, repository: repository, disconnect: {}, canRequest: { true }
		)
		let presentation = try XCTUnwrap(editor.presentation)
		_ = presentation.controls(context)
		XCTAssertNil(rendered)
		editor.connect()
		device.updatePreviewConnection(.connected)
		reader.connect()
		_ = presentation.controls(context)
		let original = try XCTUnwrap(rendered)
		let generation = try XCTUnwrap(model.componentGeneration)
		XCTAssertTrue(session.components === original)
		editor.disconnect()
		XCTAssertTrue(events.isEmpty)
		XCTAssertEqual(model.componentGeneration, generation)
		reader.disconnect()
		XCTAssertEqual(events, ["last", "first"])
		XCTAssertNil(session.components)
		XCTAssertNil(model.componentGeneration)
		device.updatePreviewConnection(.disconnected())
		editor.connect()
		device.updatePreviewConnection(.connected)
		_ = presentation.controls(context)
		XCTAssertFalse(rendered === original)
		XCTAssertNotEqual(model.componentGeneration, generation)
		var rejected = false
		original.frame.send(ArduinoR4Matrix()) { result in
			if case .notSent = result { rejected = true }
		}
		XCTAssertTrue(rejected)
		repository.shutdown()
		XCTAssertEqual(events, ["last", "first", "last", "first"])
	}

	func testScopedRelayRouteExpiresAcrossPhysicalGenerations() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Relay")
		scanner.devices = [device]
		let address = DeviceAddress(
			component: JoveComponent.motion,
			category: JoveCategory.power,
			subCategory: EmptySubCategory(),
			channel: PropertyChannel.property
		)
		repository.addScanner(scanner) { device in
			BLEComponentSession(device: device) { scope in
				scope.powerFunctions(at: address)
			}.facility(icon: .generic, report: { _ in .init() })
		}
		let entry = try XCTUnwrap(repository.facilities.first)
		let model = try XCTUnwrap(entry.facility as? ComponentFacility<PFBLETransmitter?>)
		entry.connect()
		device.updatePreviewConnection(.connected)
		let old = try XCTUnwrap(model.components)
		XCTAssertEqual(old.pfConnectionState, .connected)
		entry.disconnect()
		XCTAssertTrue(old.pfConnectionState.isDisconnected)
		device.updatePreviewConnection(.disconnected())
		entry.connect()
		device.updatePreviewConnection(.connected)
		let current = try XCTUnwrap(model.components)
		XCTAssertEqual(current.pfConnectionState, .connected)
		XCTAssertTrue(old.pfConnectionState.isDisconnected)
		repository.shutdown()
	}

	func testScopedRFIDReportsCurrentSampleAndRetiresObservation() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Reader")
		let locations = RFIDLocations()
		scanner.devices = [device]
		let address = DeviceAddress(
			component: JoveComponent.system,
			category: JoveCategory.address,
			subCategory: EmptySubCategory(),
			channel: PropertyChannel.feedback
		)
		repository.addScanner(scanner) { device in
			BLEComponentSession(device: device) { scope in
				scope.rfid(at: address, recordingIn: locations, location: "Reader")
			}.facility(icon: .generic, report: { .init(reader: $0, device: device) })
		}
		let entry = try XCTUnwrap(repository.facilities.first)
		let model = try XCTUnwrap(entry.facility as? ComponentFacility<BLERFIDProducer?>)
		entry.connect()
		device.updatePreviewConnection(.connected)
		let reader = try XCTUnwrap(model.components)
		XCTAssertNil(model.operationalStatus.sighting)
		reader.receive(.init(reader: 1, timeStampMS: 0, id: Data([7])))
		XCTAssertEqual(locations.latest?.station, device.id)
		XCTAssertEqual(model.operationalStatus.sighting?.sample.rfid.id, Data([7]))
		entry.disconnect()
		XCTAssertNil(model.operationalStatus.sighting)
		reader.receive(.init(reader: 1, timeStampMS: 0, id: Data([8])))
		XCTAssertNil(reader.currentRFID)
		XCTAssertEqual(locations.latest?.sample.rfid.id, Data([7]))
		repository.shutdown()
	}

	func testContextBindingChecksCurrentHostPermissionAndEntryActivity() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Cube")
		scanner.devices = [device]
		let wiring = try CircuitCubeWiring([
			.init("motor", title: "Motor", role: .motor(idlePercent: 10), ports: [.a])
		])
		let model = CircuitCubeFacility(device: device, wiring: wiring, locations: nil, delivery: .paced)
		repository.addScanner(scanner) { _ in model }
		let entry = try XCTUnwrap(repository.facilities.first)
		entry.connect()
		device.updatePreviewConnection(.connected)
		let output = try XCTUnwrap(model.session?.outputs.first)
		var permitted = false
		let context = FacilityViewContext(
			entry: entry, repository: repository, disconnect: {}, canRequest: { permitted }
		)
		let binding = context.binding(output)
		binding.wrappedValue = 40
		XCTAssertEqual(output.control, 0)
		permitted = true
		binding.wrappedValue = 40
		XCTAssertEqual(output.control, 40)
		entry.disconnect()
		binding.wrappedValue = 80
		XCTAssertNotEqual(output.control, 80)
		repository.shutdown()
	}

	func testTypedAssemblyAcrossScannersAndRediscovery() throws {
		let repository = FacilityRepository()
		let displays = CompositionScanner()
		let readers = CompositionScanner()
		let display = BLEDevice(preview: "Display")
		let reader = BLEDevice(preview: "Reader")
		let assemblyID = UUID()
		let facilityID = UUID()
		let locations = RFIDLocations()
		var constructions = 0

		repository.addScanner(displays, presentFacilities: false) {
			InspectionFacility(device: $0, icon: .arduino)
		}
		repository.addScanner(readers, presentFacilities: false) {
			RFIDStation(
				device: $0, location: "Reader", locations: locations, address: .init(),
				hasDisplay: false, icon: .generic, forwardTo: nil
			)
		}
		XCTAssertTrue(repository.addComposition(
			id: assemblyID,
			resolve: { resolver -> DisplayAndReader? in
				guard let first = resolver.require(InspectionFacility.self, device: display.id),
					let second = resolver.require(RFIDStation.self, device: reader.id) else { return nil }
				return DisplayAndReader(display: first, reader: second)
			},
			make: { components, connection in
				constructions += 1
				return [.init(ComponentFacility(
					id: facilityID, names: DeviceNames(reported: "Station"), components: components,
					connection: connection, icon: .generic, autoConnects: false,
					report: { _ in DeviceStatus() }
				))]
			}
		))
		displays.devices = [display]
		repository.refresh()
		XCTAssertTrue(repository.facilities.isEmpty)
		readers.devices = [reader]
		repository.refresh()
		let entry = try XCTUnwrap(repository.facilities.first)
		let typed = try XCTUnwrap(entry.facility as? ComponentFacility<DisplayAndReader>)
		XCTAssertTrue(typed.components.display.device === display)
		XCTAssertTrue(typed.components.reader.device === reader)
		XCTAssertEqual(entry.id.facility, facilityID)
		XCTAssertEqual(constructions, 1)

		entry.connect()
		display.updatePreviewConnection(.connected)
		let failure = ConnectionError(.timedOut, progress: .establishing)
		reader.updatePreviewConnection(.disconnected(failure))
		XCTAssertEqual(entry.connectionState, .disconnected(failure))
		entry.connect()
		reader.updatePreviewConnection(.connected)
		XCTAssertEqual(entry.connectionState, .connected)
		display.names.reported = "Renamed"
		repository.refresh()
		XCTAssertTrue(repository.facilities.first === entry)
		XCTAssertEqual(constructions, 1)

		let oldReader = typed.components.reader
		readers.devices = []
		repository.refresh()
		XCTAssertTrue(entry.isRemoved)
		XCTAssertFalse(entry.isActive)
		XCTAssertNil(oldReader.components?.reader)
		XCTAssertTrue(repository.facilities.isEmpty)
		readers.devices = [reader]
		repository.refresh()
		let replacement = try XCTUnwrap(repository.facilities.first)
		XCTAssertEqual(replacement.id, entry.id)
		XCTAssertFalse(replacement === entry)
		XCTAssertEqual(constructions, 2)
		entry.connect()
		XCTAssertFalse(entry.isActive)
		repository.removeComposition(assemblyID)
		XCTAssertTrue(replacement.isRemoved)
		XCTAssertTrue(repository.facilities.isEmpty)
	}

	func testTwoLogicalRolesShareOneTypedSession() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Panel")
		scanner.devices = [device]
		var builds = 0
		var invalidations = 0
		let session = BLEComponentSession(
			device: device,
			make: { device in
				builds += 1
				return ArduinoDisplay(device: device)
			},
			invalidate: { display in
				invalidations += 1
				display.frame.invalidate()
			}
		)
		let firstID = UUID(), secondID = UUID()
		repository.addScanner(scanner, presentFacilities: true) { _ in
			ComponentFacility(
				id: firstID, names: DeviceNames(reported: "Editor"), components: session,
				connection: session.connection, icon: .arduino, autoConnects: false,
				report: { _ in DeviceStatus() }
			)
			ComponentFacility(
				id: secondID, names: DeviceNames(reported: "Monitor"), components: session,
				connection: session.connection, icon: .arduino, autoConnects: false,
				report: { _ in DeviceStatus() }
			)
		}
		let first = try XCTUnwrap(repository.facilities.first(where: { $0.id.facility == firstID }))
		let second = try XCTUnwrap(repository.facilities.first(where: { $0.id.facility == secondID }))
		first.connect()
		device.updatePreviewConnection(.connected)
		let original = try XCTUnwrap(session.components)
		second.connect()
		first.disconnect()
		XCTAssertEqual(builds, 1)
		XCTAssertEqual(invalidations, 0)
		XCTAssertTrue(session.components === original)
		second.disconnect()
		XCTAssertEqual(invalidations, 1)
		XCTAssertNil(session.components)
		device.updatePreviewConnection(.disconnected())
		first.connect()
		XCTAssertEqual(builds, 2)
		XCTAssertFalse(session.components === original)
		repository.shutdown()
		XCTAssertEqual(invalidations, 2)
	}

	func testIndependentCompositionsShareTheirRequiredConnection() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Reader")
		scanner.devices = [device]
		let locations = RFIDLocations()
		repository.addScanner(scanner, presentFacilities: false) {
			RFIDStation(
				device: $0, location: "Reader", locations: locations, address: .init(),
				hasDisplay: true, icon: .arduino, forwardTo: nil
			)
		}
		let ids = [UUID(), UUID()]
		for id in ids {
			repository.addComposition(
				id: id,
				names: DeviceNames(reported: id.uuidString),
				icon: .generic,
				resolve: { $0.require(RFIDStation.self, device: device.id) }
			)
		}
		let first = try XCTUnwrap(repository.facilities.first(where: { $0.id.facility == ids[0] }))
		let second = try XCTUnwrap(repository.facilities.first(where: { $0.id.facility == ids[1] }))
		let station = try XCTUnwrap((first.facility as? ComponentFacility<RFIDStation>)?.components)
		first.connect()
		device.updatePreviewConnection(.connected)
		let reader = try XCTUnwrap(station.components?.reader)
		second.connect()
		repository.removeComposition(ids[0])
		XCTAssertTrue(first.isRemoved)
		XCTAssertTrue(second.isActive)
		XCTAssertTrue(station.components?.reader === reader)
		XCTAssertEqual(second.connectionState, .connected)
		second.disconnect()
		XCTAssertNil(station.components?.reader)
		repository.shutdown()
	}

	func testHiddenPowerComponentRetainsReviewedStopRoute() throws {
		let repository = FacilityRepository()
		let scanner = CompositionScanner()
		let device = BLEDevice(preview: "Power")
		scanner.devices = [device]
		let wiring = try CircuitCubeWiring([
			.init("motor", title: "Motor", role: .motor(idlePercent: 10), ports: [.a])
		])
		repository.addScanner(scanner, presentFacilities: false) {
			CircuitCubeFacility(device: $0, wiring: wiring, locations: nil, delivery: .paced)
		}
		let id = UUID()
		repository.addComposition(id: id, resolve: { $0.require(CircuitCubeFacility.self, device: device.id) }) { cube, link in
			ComponentFacility(
				id: id, names: DeviceNames(reported: "Power panel"), components: cube,
				connection: link, icon: .generic, autoConnects: false,
				report: { _ in DeviceStatus() }
			)
		}
		let entry = try XCTUnwrap(repository.facilities.first)
		let panel = try XCTUnwrap(entry.facility as? ComponentFacility<CircuitCubeFacility>)
		let system = FacilitySystem(repository: repository, locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		XCTAssertTrue(system.report(selected: nil).status.stopTargets.isEmpty)
		entry.connect()
		device.updatePreviewConnection(.connected)
		let channel = try XCTUnwrap(panel.components.session?.outputs.first)
		XCTAssertTrue(channel.request(50))
		let report = system.report(selected: entry.id)
		XCTAssertEqual(report.status.devices.count, 1)
		XCTAssertEqual(report.status.stopTargets.count, 1)
		XCTAssertTrue(channel.request(75))
		XCTAssertFalse(system.requestAllOff(matching: report, selected: entry.id))
		let current = system.report(selected: entry.id)
		XCTAssertTrue(system.requestAllOff(matching: current, selected: entry.id))
		XCTAssertEqual(channel.control, 0)
		repository.shutdown()
	}

	func testAmbiguousHardwareDoesNotConstructUntilUnique() throws {
		let repository = FacilityRepository()
		let first = CompositionScanner(), second = CompositionScanner()
		let device = BLEDevice(preview: "Panel")
		first.devices = [device]
		second.devices = [device]
		for scanner in [first, second] {
			repository.addScanner(scanner, presentFacilities: false) {
				InspectionFacility(device: $0, icon: .generic)
			}
		}
		let id = UUID()
		var constructions = 0
		repository.addComposition(id: id, resolve: { $0.require(InspectionFacility.self, device: device.id) }) { panel, link in
			constructions += 1
			return [.init(ComponentFacility(
				id: id, names: DeviceNames(reported: "Panel"), components: panel,
				connection: link, icon: .generic, autoConnects: false,
				report: { _ in DeviceStatus() }
			))]
		}
		XCTAssertTrue(repository.facilities.isEmpty)
		XCTAssertEqual(constructions, 0)
		repository.removeScanner(second)
		XCTAssertEqual(repository.facilities.count, 1)
		XCTAssertEqual(constructions, 1)
		repository.shutdown()
	}
}
