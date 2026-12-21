import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class DeviceNamesTests: XCTestCase {
	func testDisplayPrecedenceAndBlankNormalization() async {
		let names = DeviceNames(
			hardware: "H",
			advertised: "A",
			reported: "R",
			fallback: "F",
			read: { "V" },
			write: nil
		)
		XCTAssertEqual(names.displayName, "R")
		let read = await names.readAPIName()
		XCTAssertEqual(read, "V")
		names.reported = " \0"
		XCTAssertEqual(names.displayName, "V")
		XCTAssertEqual(DeviceNames(hardware: "H", advertised: "A", reported: nil, fallback: "Device", read: nil, write: nil).displayName, "A")
		XCTAssertEqual(DeviceNames(hardware: "H", advertised: nil, reported: nil, fallback: "Device", read: nil, write: nil).displayName, "H")
		XCTAssertEqual(DeviceNames(hardware: nil, advertised: nil, reported: nil, fallback: "F", read: nil, write: nil).displayName, "F")
	}

	func testIndependentOptionalOperationsAndVerification() async {
		let names = DeviceNames(
			hardware: nil,
			advertised: "Advert",
			reported: nil,
			fallback: "Device",
			read: nil,
			write: { value in
				value == "Requested" ? .unverified(observed: "Actual", writeError: "Device rejected the write") : .verified(value)
			}
		)
		XCTAssertFalse(names.canReadAPIName)
		XCTAssertTrue(names.canWriteAPIName)
		let missing = await names.readAPIName()
		XCTAssertNil(missing)
		let mismatch = await names.writeAPIName("Requested")
		XCTAssertEqual(mismatch, .unverified(observed: "Actual", writeError: "Device rejected the write"))
		XCTAssertEqual(names.api, "Actual")
		let verified = await names.writeAPIName("New")
		XCTAssertEqual(verified, .verified("New"))
		XCTAssertEqual(names.displayName, "New")
		names.setAPI(read: { nil }, write: nil)
		XCTAssertTrue(names.canReadAPIName)
		XCTAssertFalse(names.canWriteAPIName)
		let unsupported = await names.writeAPIName("Ignored")
		XCTAssertEqual(unsupported, .unsupported)
		let failed = await names.readAPIName()
		XCTAssertNil(failed)
		XCTAssertEqual(names.api, "New")
		XCTAssertEqual(names.advertised, "Advert")
	}

	func testVendorNamesPreserveExactReadbackAndVerifiedWrite() async {
		let names = DeviceNames(
			hardware: nil,
			advertised: "Advertised",
			reported: "Label",
			fallback: "Device",
			read: { " Vendor " },
			write: { _ in .verified("Sanitized") }
		)
		let read = await names.readAPIName()
		XCTAssertEqual(read, " Vendor ")
		XCTAssertEqual(names.api, " Vendor ")
		let write = await names.writeAPIName(" New ")
		XCTAssertEqual(write, .verified("Sanitized"))
		XCTAssertEqual(names.api, "Sanitized")
		XCTAssertEqual(names.advertised, "Advertised")
		XCTAssertEqual(names.reported, "Label")
	}

	func testRebindingDiscardsOldOperations() async {
		let names = DeviceNames(hardware: nil, advertised: nil, reported: nil, fallback: "Device", read: nil, write: nil)
		names.setAPI(read: {
			names.setAPI(read: nil, write: nil)
			return "Stale"
		}, write: nil)
		let result = await names.readAPIName()
		XCTAssertNil(result)
		XCTAssertNil(names.api)
		XCTAssertFalse(names.canReadAPIName)
	}

	func testEarlierReadCannotReplaceVerifiedWrite() async {
		let names = DeviceNames(hardware: nil, advertised: "Advertised", reported: nil, fallback: "Device", read: nil, write: nil)
		defer { names.setAPI(read: nil, write: nil) }
		names.setAPI(read: {
			// Exercise actor reentrancy: write succeeds while the earlier
			// vendor read is still outstanding.
			let write = await names.writeAPIName("New")
			XCTAssertEqual(write, .verified("New"))
			return "Old"
		}, write: { value in .verified(value) })
		let stale = await names.readAPIName()
		XCTAssertNil(stale)
		XCTAssertEqual(names.api, "New")
		XCTAssertEqual(names.displayName, "New")
	}

	func testConcurrentWriteIsRejectedBeforeInvokingVendor() async {
		let names = DeviceNames(hardware: nil, advertised: nil, reported: nil, fallback: "Device", read: nil, write: nil)
		var invocations = [String]()
		names.setAPI(read: nil, write: { value in
			invocations.append(value)
			if value == "First" {
				let concurrent = await names.writeAPIName("Second")
				XCTAssertFalse(concurrent.isVerified)
			}
			return .verified(value)
		})
		defer { names.setAPI(read: nil, write: nil) }
		let first = await names.writeAPIName("First")
		XCTAssertEqual(first, .verified("First"))
		XCTAssertEqual(invocations, ["First"])
		XCTAssertEqual(names.api, "First")
		let next = await names.writeAPIName("Third")
		XCTAssertEqual(next, .verified("Third"))
		XCTAssertEqual(invocations, ["First", "Third"])
	}

	func testBLEHardwareAndAdvertisingDoNotOverwriteReportedLabel() {
		let device = BLEDevice(name: "Advert", deviceID: UUID(), service: .init(name: "Service"),
			hardwareName: "Configured") { _ in }
		let names = device.names
		names.reported = " App label "
		device.updateNames(advertised: "New advert", peripheral: "BLE hardware")
		XCTAssertTrue(device.names === names)
		XCTAssertEqual(names.hardware, "Configured")
		XCTAssertEqual(device.peripheralName, "BLE hardware")
		XCTAssertEqual(names.advertised, "New advert")
		XCTAssertEqual(device.name, "App label")
		names.reported = nil
		XCTAssertEqual(device.name, "New advert")
	}

	func testBonjourAdvertisementDoesNotOverwriteReportedLabel() {
		let device = MDNSDevice(preview: "Camera")
		device.reportedName = "Patio"
		device.updateAdvertisedName("Renamed service")
		XCTAssertEqual(device.names.advertised, "Renamed service")
		XCTAssertEqual(device.name, "Patio")
		device.reportedName = nil
		XCTAssertEqual(device.name, "Renamed service")
	}
}
