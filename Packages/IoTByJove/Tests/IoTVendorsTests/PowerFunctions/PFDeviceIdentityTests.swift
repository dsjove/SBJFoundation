import Foundation
import XCTest
import IoTByJove
import IoTVendors

@MainActor
final class PFDeviceIdentityTests: XCTestCase {
	private struct Metadata: PFMeta {
		let id: Data
		let channel: UInt8 = 1
		let mode: PFMode = .combo
		let timeout: TimeInterval = 0
	}

	private struct Transmitter: PFTransmitter {
		var pfConnectionState: ConnectionState { .connected }
		func transmit(cmd: PFCommand) {}
	}

	func testShortReaderIDPreservesTrailingZeroPadding() throws {
		let device = PFDevice(
			info: Metadata(id: Data([0x01, 0x8F, 0xA0, 0xFF, 0x23])),
			transmitter: Transmitter()
		)
		let expected = try XCTUnwrap(UUID(uuidString: "018FA0FF-2300-0000-0000-000000000000"))
		XCTAssertEqual(device.id, expected)
	}
}
