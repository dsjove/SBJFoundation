import Foundation
import XCTest
import IoTByJove
import IoTFacilities

@MainActor
final class DeviceReportTests: XCTestCase {
	func testReportDoesNotIssueCommandsOrInventFeedback() throws {
		var writes: [Double] = []
		let output = PowerChannel<Bool>(
			nomenclature: .init(title: "Motor"),
			role: .motor(idlePercent: 25),
			allowsCalibration: false,
			available: { true },
			feedback: { nil }
		) { value, done in
			writes.append(value)
			done(true)
		}
		output.control = 20
		let device = BLEDevice(preview: "Test")
		let report = DeviceReport(
			device: device,
			sessionID: UUID(),
			revisions: [output.requestRevision],
			requests: [OutputStatus(output)],
			battery: "",
			disclose: { _ in false }
		)
		let saved = try JSONEncoder().encode(report.status)
		let detached = try JSONDecoder().decode(DeviceStatus.self, from: saved)
		XCTAssertEqual(writes, [0])
		output.control = 40
		let first = try XCTUnwrap(detached.requestedOutputs.first)
		XCTAssertEqual(first.requestedPercent, 20)
		XCTAssertEqual(first.calibratedPercent, 0)
		XCTAssertNil(first.measuredPercent)
		XCTAssertEqual(writes, [0, 40])
	}

	func testInspectionIsManual() throws {
		let device = BLEDevice(preview: "Sensor")
		let catalog = FacilityRegistrationIndex([BLEFacilityRegistration.inspect(device.service, icon: .generic)], fallback: { _ in return [] })
		let inspection = try XCTUnwrap(catalog.makeFacilities(for: device, service: device.service).first?.facility as? InspectionFacility)
		XCTAssertFalse(inspection.autoConnects)
		XCTAssertTrue(inspection.device === device)
	}
}

extension DeviceReportTests {
	func testReportIncludesIndependentNameSources() throws {
		let device = BLEDevice(name: "Advertising", deviceID: UUID(), service: .init(name: "Service"),
			hardwareName: "Hardware") { _ in }
		let facility = InspectionFacility(device: device, icon: .generic)
		XCTAssertTrue(facility.names === device.names)
		facility.names.reported = "Local label"
		XCTAssertEqual(facility.name, "Local label")
		XCTAssertEqual(facility.names.hardware, "Hardware")
		let report = DeviceReport(device: device, sessionID: UUID(), revisions: [], requests: [], battery: "", disclose: { _ in false })
		XCTAssertEqual(report.status.name, "Local label")
		XCTAssertEqual(report.status.hardwareName, "Hardware")
		XCTAssertEqual(report.status.advertisedName, "Advertising")
		XCTAssertNil(report.status.apiName)
		XCTAssertEqual(report.status.reportedName, "Local label")
		let old = try JSONEncoder().encode(report.status)
		let decoded = try JSONDecoder().decode(DeviceStatus.self, from: old)
		XCTAssertEqual(decoded, report.status)
	}
}


extension DeviceReportTests {
	func testInspectionRegistrationSuppliesResourceWithoutTypeSwitch() throws {
		let service = BLEServiceIdentity(name: "Example")
		let catalog = FacilityRegistrationIndex([
			BLEFacilityRegistration.inspect(service, icon: FacilityIcon("custom-icon"))
		])
		let device = BLEDevice(name: "Advertised", deviceID: UUID(), service: service) { _ in }
		let facility = try XCTUnwrap(catalog.makeFacilities(for: device, service: service).first?.facility)
		XCTAssertEqual(facility.icon.resourceName, "custom-icon")
		XCTAssertTrue(facility.names === device.names)
	}
}
