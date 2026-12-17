import Foundation
import XCTest
import IoTByJove
@testable import IoTVendors

@MainActor
final class CircuitCubeExchangeTests: XCTestCase {
	func testVoltageRejectsBinaryStatusAndNonfiniteValues() {
		XCTAssertEqual(CircuitCube.voltage(Data("3.75\r\n".utf8)), 3.75)
		for bytes in [Data([0]), Data([1]), Data("NaN".utf8), Data("Tenka1234".utf8), Data("inf".utf8)] {
			XCTAssertNil(CircuitCube.voltage(bytes))
		}
	}

	func testSuccessfulOrMissingAcknowledgementRequiresOneRead() async {
		let outcomes: [BLEUARTOutcome] = [.response(Data([0])), .timedOut]
		for outcome in outcomes {
			var reads = 0
			let result = await CircuitCube.verifyRename("Train", after: outcome) {
				reads += 1
				return "Train"
			}
			XCTAssertEqual(reads, 1)
			XCTAssertEqual(result, .verified)
		}
	}

	func testReadbackMismatchAndSilenceAreDistinct() async {
		let mismatch = await CircuitCube.verifyRename("Train", after: .response(Data([0]))) { "Old" }
		let silent = await CircuitCube.verifyRename("Train", after: .timedOut) { nil }
		XCTAssertEqual(mismatch, .mismatch("Old"))
		XCTAssertEqual(silent, .unconfirmed)
	}

	func testFailedWriteAndRejectionNeverTriggerReadback() async {
		let outcomes: [BLEUARTOutcome] = [
			.writeFailed(.notSent(.unsupported)), .cancelled, .disconnected, .overloaded, .unavailable, .replaced,
			.invalidRequest, .sent, .acknowledged, .response(Data([1])), .response(Data([2]))
		]
		for outcome in outcomes {
			let result = await CircuitCube.verifyRename("Train", after: outcome) {
				XCTFail("Unexpected read after \(outcome)")
				return "Train"
			}
			XCTAssertEqual(result, outcome == .response(Data([1])) ? .rejected : .unconfirmed)
		}
	}
}
