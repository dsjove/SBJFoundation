import XCTest
import IoTByJove

final class DeviceAddressTests: XCTestCase {
	func testChangingChannelPreservesAddressPrefix() {
		let address = DeviceAddress(
			component: EmptyComponent(0x81),
			category: EmptyCategory(0x42),
			subCategory: EmptySubCategory(0x23),
			channel: PropertyChannel.control
		)
		XCTAssertEqual(address.pack(), Data([0x81, 0x42, 0x23, 1]))
		XCTAssertEqual(address.apply(channel: PropertyChannel.feedback).pack(), Data([0x81, 0x42, 0x23, 2]))
		XCTAssertEqual(address.apply(channel: UARTChannel.rx).pack(), Data([0x81, 0x42, 0x23, 3]))
		XCTAssertEqual(address, address.apply(channel: UARTChannel.duplex))
	}
}
