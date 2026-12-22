import Foundation
import XCTest
import IoTFacilities

@MainActor
final class FacilityEventLogTests: XCTestCase {
	func testRepeatedMessagesRetainIndependentTimesAndBoundedHistory() {
		let log = FacilityEventLog(capacity: 2)
		let first = Date(timeIntervalSince1970: 10)
		let second = Date(timeIntervalSince1970: 20)
		let third = Date(timeIntervalSince1970: 30)
		log.append("Connecting", at: first)
		log.append("Connected", at: second)
		let retained = log.entries.last?.id
		log.append("Connected", at: third)
		XCTAssertEqual(log.entries.map(\.timestamp), [second, third])
		XCTAssertEqual(log.entries.map(\.message), ["Connected", "Connected"])
		XCTAssertEqual(log.entries.first?.id, retained)
		XCTAssertNotEqual(log.entries.first?.id, log.entries.last?.id)
	}
}
