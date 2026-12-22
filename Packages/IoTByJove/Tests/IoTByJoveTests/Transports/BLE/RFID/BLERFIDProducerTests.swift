import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLERFIDProducerTests: XCTestCase {
	func testKnownWorkingReaderSamplingSemantics() {
		let producer = BLERFIDProducer(
			device: NullBLECharacteristicAccess(),
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback,
			noiseThresholdMS: 3_000,
			silenceThresholdSecs: 0
		)
		let id = Data([1, 2, 3, 4])

		producer.receive(.init(reader: 1, timeStampMS: 1_000, id: id))
		XCTAssertEqual(producer.currentRFID?.count, 1)
		XCTAssertEqual(producer.currentRFID?.anotherRound, true)

		producer.receive(.init(reader: 1, timeStampMS: 2_000, id: id))
		XCTAssertEqual(producer.currentRFID?.count, 1)
		XCTAssertEqual(producer.currentRFID?.anotherRound, false)

		producer.receive(.init(reader: 1, timeStampMS: 5_500, id: id))
		XCTAssertEqual(producer.currentRFID?.count, 2)
		XCTAssertEqual(producer.currentRFID?.anotherRound, true)
	}

	func testRetiredReaderRejectsTransportAndDirectSamples() {
		let link = TestBroadcaster()
		let address = DeviceAddress(
			component: EmptyComponent(0), category: EmptyCategory(0),
			subCategory: EmptySubCategory(0), channel: PropertyChannel.feedback
		)
		let reader = BLERFIDProducer(
			device: link, component: address.component, category: address.category,
			subCategory: address.subCategory, channel: address.channel,
			noiseThresholdMS: 3_000, silenceThresholdSecs: 0
		)
		var samples: [SampledRFIDDetection] = []
		_ = reader.subscribe { samples.append($0) }
		let event = RFIDDetection(reader: 1, timeStampMS: 42, id: Data([7]))
		link.emit(event.pack(), on: address)
		XCTAssertEqual(samples.count, 1)
		reader.invalidate()
		reader.invalidate()
		XCTAssertNil(reader.currentRFID)
		link.emit(event.pack(), on: address)
		reader.receive(event)
		XCTAssertEqual(samples.count, 1)
		XCTAssertNil(reader.currentRFID)
	}

	func testZeroRFIDAndResetClearCurrentDetection() {
		let producer = BLERFIDProducer(
			device: NullBLECharacteristicAccess(),
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback,
			noiseThresholdMS: 3_000,
			silenceThresholdSecs: 0
		)

		producer.receive(.init(reader: 1, timeStampMS: 1, id: Data([1])))
		XCTAssertNotNil(producer.currentRFID)

		producer.receive(.init(reader: 1, timeStampMS: 2, id: Data([0, 0])))
		XCTAssertNil(producer.currentRFID)

		producer.receive(.init(reader: 1, timeStampMS: 3, id: Data([2])))
		producer.resetRFID()
		XCTAssertNil(producer.currentRFID)
	}
}

extension BLERFIDProducerTests {
	func testIndependentSampleSubscriptions() {
		let link = TestBroadcaster()
		let address = DeviceAddress(component: EmptyComponent(0), category: EmptyCategory(0), subCategory: EmptySubCategory(0), channel: PropertyChannel.feedback)
		let producer = BLERFIDProducer(
			device: link,
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback,
			noiseThresholdMS: 3_000,
			silenceThresholdSecs: 0
		)
		let first = SampleCollector()
		let second = SampleCollector()
		let key = producer.subscribe(first)
		let other = producer.subscribe(second)
		let event = RFIDDetection(reader: 1, timeStampMS: 42, id: Data([1, 0]))
		link.emit(event.pack(), on: address)
		link.emit(event.pack(), on: address)
		producer.unsubscribe(key)
		link.emit(event.pack(), on: address)
		producer.unsubscribe(other)
		XCTAssertEqual(first.samples.map(\.anotherRound), [true, false])
		XCTAssertEqual(second.samples.map(\.rfid), [event, event, event])
	}
}

@MainActor
private final class SampleCollector: RFIDConsumer {
	var samples: [SampledRFIDDetection] = []
	func consumeRFID(_ detection: SampledRFIDDetection) { samples.append(detection) }
}

extension BLERFIDProducerTests {
	func testReaderChangeStartsNewSequenceEvenForIdenticalTag() {
		let reader = BLERFIDProducer(
			device: NullBLECharacteristicAccess(),
			component: EmptyComponent(0),
			category: EmptyCategory(0),
			subCategory: EmptySubCategory(0),
			channel: PropertyChannel.feedback,
			noiseThresholdMS: 3_000,
			silenceThresholdSecs: 0
		)
		reader.receive(.init(reader: 1, timeStampMS: 100, id: Data([7])))
		reader.receive(.init(reader: 2, timeStampMS: 101, id: Data([7])))
		XCTAssertEqual(reader.currentRFID?.count, 1)
		XCTAssertEqual(reader.currentRFID?.anotherRound, true)
	}
}
