import Foundation
import XCTest
import IoTByJove

@MainActor
private enum Motor {
	@DeviceProperty
	static let power = DeviceAddress(
		component: EmptyComponent(2),
		category: EmptyCategory(3),
		subCategory: EmptySubCategory(4),
		channel: PropertyChannel.property
	)
}

@MainActor
private final class Link: BLECharacteristicAccess {
	var writes: [Data] = []
	var subscribed: DeviceAddress?
	var deliver: (@MainActor (Data) -> Void)?

	func cachedValue(for value: DeviceAddress) -> Data? { nil }
	func request(value: DeviceAddress) -> BLEReadRequestResult { .queued }

	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		writes.append(value.pack() + data)
		confirmed?(.sentOnly)
	}

	func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with receive: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		subscribed = characteristic
		deliver = receive
		return DeviceSubscription { [weak self] in self?.deliver = nil }
	}
}

@MainActor
final class DevicePropertyTests: XCTestCase {
	func testFactorySeparatesControlFromFeedback() {
		let link = Link()
		let power = Motor.powerProperty(on: link, transformer: ScaledTransformer<Int8>(10), defaultValue: 0.2)
		XCTAssertTrue(link.writes.isEmpty)
		XCTAssertEqual(power.control, 0.2)
		XCTAssertEqual(link.subscribed?.pack(), Data([2, 3, 4, 2]))
		power.control = -0.5
		XCTAssertEqual(link.writes, [Data([2, 3, 4, 1, 0xFB])])
		link.deliver?(Data([7]))
		XCTAssertEqual(power.feedback, 0.7)
		XCTAssertEqual(power.control, -0.5)
		XCTAssertEqual(link.writes.count, 1)
	}

	func testFactoryCreatesIndependentSubscriptions() {
		let a = Link()
		let b = Link()
		let first = Motor.powerProperty(on: a, transformer: IdentityTransformer<UInt8>(), defaultValue: 0)
		let second = Motor.powerProperty(on: b, transformer: IdentityTransformer<UInt8>(), defaultValue: 0)
		a.deliver?(Data([8]))
		XCTAssertEqual(first.feedback, 8)
		XCTAssertEqual(second.feedback, 0)
		XCTAssertNotEqual(first.id, second.id)
	}
}
