import Foundation
import XCTest
import IoTByJove
import IoTVendors
import SBJStructure
@testable import IoTFacilities

@MainActor
final class DockingFacilityTests: XCTestCase {
	func testReadOnlyFeedbackDistinguishesUnknownFromUndocked() {
		let source = DockingSource()
		let register = JoveRegister<UInt8>(device: source, feedback: DeviceAddress(), control: nil)
		let dock = DockingFeedback(register: register, decode: {
			switch $0 {
			case 4: DockingState.none
			case 7: .charging
			default: nil
			}
		})
		XCTAssertNil(dock.state)
		XCTAssertFalse(dock.hasContent)
		source.emit(4)
		XCTAssertEqual(dock.state, DockingState.none)
		XCTAssertTrue(dock.hasContent)
		source.emit(7)
		XCTAssertEqual(dock.state, .charging)
		source.emit(99)
		XCTAssertNil(dock.state)
		XCTAssertEqual(dock.reportedCode, 99)
		XCTAssertEqual(DockingFeedback.propertyMetadata(for: \.state)?.access, .readOnly)
		XCTAssertEqual(DockingFeedback.propertyMetadata(for: \.reportedCode)?.access, .readOnly)
		register.invalidate()
		source.emit(4)
		XCTAssertNil(dock.reportedCode)
		XCTAssertFalse(dock.hasContent)
		XCTAssertEqual(source.writes, 0)
	}
	func testUnavailableStationSensorClearsChargingFeedback() {
		let source = DockingSource()
		let register = JoveRegister<UInt8>(device: source, feedback: DeviceAddress(), control: nil)
		let dock = DockingFeedback(register: register, decode: DockingState.init(rawValue:))
		source.emit(2)
		XCTAssertEqual(dock.state, .charging)
		// Firmware default without configured docking hardware.
		source.emit(0xff)
		XCTAssertNil(dock.state)
		XCTAssertEqual(dock.reportedCode, 0xff)
		XCTAssertEqual(source.writes, 0)
	}

	func testStandaloneDockingRegistrationOwnsOnlyItsPhysicalLease() throws {
		let device = BLEDevice(preview: "Dock")
		let repository = FacilityRepository()
		let scanner = DockingScanner()
		scanner.devices = [device]
		let rule = BLEFacilityRegistration.docking(
			device.service,
			address: DeviceAddress(),
			decode: DockingState.init(rawValue:)
		)
		let index = FacilityRegistrationIndex([rule], fallback: { _ in return [] })
		repository.addScanner(scanner, presentFacilities: true) {
			index.makeFacilities(for: $0, service: $0.service)
		}
		let entry = try XCTUnwrap(repository.facilities.first)
		let dock = try XCTUnwrap(entry.facility as? DockingFacility)
		XCTAssertNil(dock.components)
		entry.connect()
		device.updatePreviewConnection(.connected)
		XCTAssertNotNil(dock.components)
		XCTAssertNil(dock.components?.reportedCode)
		entry.disconnect()
		XCTAssertNil(dock.components)
		repository.shutdown()
	}

}

@MainActor
private final class DockingSource: BLECharacteristicAccess {
	private var receive: (@MainActor (Data) -> Void)?
	private(set) var writes = 0

	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		writes += 1
		confirmed?(.sentOnly)
	}

	func request(value: DeviceAddress) -> BLEReadRequestResult { .queued }
	func cachedValue(for value: DeviceAddress) -> Data? { nil }

	func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		receive = with
		return DeviceSubscription { [weak self] in self?.receive = nil }
	}

	func emit(_ byte: UInt8) { receive?(Data([byte])) }
}


@MainActor
private final class DockingScanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}
