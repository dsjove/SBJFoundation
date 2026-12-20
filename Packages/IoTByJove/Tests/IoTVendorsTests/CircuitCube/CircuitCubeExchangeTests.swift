import Foundation
import XCTest
import IoTByJove
@testable import IoTVendors

@MainActor
final class CircuitCubeExchangeTests: XCTestCase {
	func testRenameStatusSupportsLineFramingWithoutAcceptingUnknownPayloads() {
		for value in [Data([0]), Data([0, 13, 10]), Data("0\r\n".utf8)] {
			XCTAssertEqual(CircuitCube.renameStatus(value), 0)
		}
		for value in [Data([1]), Data([1, 13, 10]), Data("1\r\n".utf8)] {
			XCTAssertEqual(CircuitCube.renameStatus(value), 1)
		}
		for value in [Data(), Data([2]), Data("Hello\r\n".utf8), Data("01".utf8)] {
			XCTAssertNil(CircuitCube.renameStatus(value))
		}
	}

	func testVoltageRejectsBinaryStatusAndNonfiniteValues() {
		XCTAssertEqual(CircuitCube.voltage(Data("3.75\r\n".utf8)), 3.75)
		for bytes in [Data([0]), Data([1]), Data("NaN".utf8), Data("Tenka1234".utf8), Data("inf".utf8)] {
			XCTAssertNil(CircuitCube.voltage(bytes))
		}
	}

	func testEveryWriteOutcomeCanBeVerifiedByOneMatchingRead() async {
		let outcomes: [BLEUARTOutcome] = [
			.response(Data([0])), .timedOut, .writeFailed(.notSent(.unsupported)),
			.cancelled, .disconnected, .overloaded, .unavailable, .replaced,
			.invalidRequest, .sent, .acknowledged, .response(Data([1])), .response(Data([2]))
		]
		for outcome in outcomes {
			var reads = 0
			let result = await CircuitCube.verifyRename("Train", after: outcome) {
				reads += 1
				return "Train"
			}
			XCTAssertEqual(reads, 1)
			XCTAssertEqual(result, .verified("Train"))
		}
	}

	func testUnexpectedAcknowledgementPreservedOnMismatch() async {
		let bytes = Data("unexpected\r\n".utf8)
		let result = await CircuitCube.verifyRename("New", after: .response(bytes)) { "Old" }
		guard case .unverified(let observed, let error) = result else {
			XCTFail("Expected failed verification")
			return
		}
		XCTAssertEqual(observed, "Old")
		XCTAssertNotNil(error)
	}

	func testReadbackMismatchAndSilenceAreDistinct() async {
		let mismatch = await CircuitCube.verifyRename("Train", after: .response(Data([0]))) { "Old" }
		let silent = await CircuitCube.verifyRename("Train", after: .timedOut) { nil }
		XCTAssertEqual(mismatch, .unverified(observed: "Old", writeError: nil))
		XCTAssertEqual(silent, .unverified(observed: nil, writeError: "Rename acknowledgement timed out."))
	}

	func testAcknowledgedRenameWaitsForDelayedReadback() async {
		var replies: [String?] = ["Old", nil, "New"]
		var reads = 0
		let result = await CircuitCube.verifyRename("New", after: .response(Data([0]))) {
			reads += 1
			return replies.removeFirst()
		}
		XCTAssertEqual(result, .verified("New"))
		XCTAssertEqual(reads, 3)
	}

	func testRenameRetriesAreBoundedAndReturnLastObservedName() async {
		var reads = 0
		let result = await CircuitCube.verifyRename("New", after: .response(Data([0]))) {
			reads += 1
			return reads == 1 ? "Earlier" : (reads == 3 ? "Current" : nil)
		}
		XCTAssertEqual(reads, 4)
		XCTAssertEqual(result, .unverified(observed: "Current", writeError: nil))
	}

	func testFailedWritePreservesDiagnosticAndObservedName() async {
		let failure = BLEUARTFailure.transport(domain: "Fixture", code: 17)
		var reads = 0
		let result = await CircuitCube.verifyRename("Train", after: .writeFailed(failure)) {
			reads += 1
			return reads == 1 ? "Old" : nil
		}
		XCTAssertEqual(reads, 4)
		XCTAssertEqual(result, .unverified(observed: "Old", writeError: "BLE write failed: \(failure)"))
	}

	func testRejectedWritePreservesDiagnosticWhenReadbackFails() async {
		let result = await CircuitCube.verifyRename("Train", after: .response(Data([1]))) { nil }
		XCTAssertEqual(result, .unverified(observed: nil, writeError: "Device rejected the rename (status 1)."))
	}
}
