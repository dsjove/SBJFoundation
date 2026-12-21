import XCTest
import SBJLocalization
import IoTByJove

final class IoTNomenclatureTests: XCTestCase {
	func testScannerActionsHaveIconsAndAccessibleTitles() {
		for action in [IoTNomenclature.iotScan, IoTNomenclature.iotPauseScan, IoTNomenclature.iotResetScan] {
			XCTAssertNotNil(action.symbol)
			XCTAssertFalse(action.title.isEmpty)
		}
		XCTAssertNotEqual(IoTNomenclature.iotScan.symbol, IoTNomenclature.iotPauseScan.symbol)
		XCTAssertNotEqual(IoTNomenclature.iotResetScan.symbol, IoTNomenclature.iotScan.symbol)
		XCTAssertNotEqual(IoTNomenclature.iotResetScan.symbol, IoTNomenclature.iotPauseScan.symbol)
		XCTAssertEqual(IoTNomenclature.iotScanPaused, IoTNomenclature.all["iot.scanPaused"])
	}


	func testConnectionPresentationTracksStateAndSymbol() {
		let states: [(ConnectionState, String)] = [
			(.connecting(.initiating), "iot.connecting"), (.connected, "iot.connected"), (.disconnected(nil), "iot.disconnected")
		]
		for (state, key) in states {
			XCTAssertEqual(state.stateNomenclature, IoTNomenclature.all[key])
			XCTAssertEqual(state.stateNomenclature.symbol, state.symbol)
			XCTAssertEqual(state.presentedValue, state.stateNomenclature.title)
			XCTAssertEqual(state.accessibilityValue, state.stateNomenclature.accessibility.accessibilityLabel)
		}
	}

	func testTypeDefaultsResolveToDistinctConcepts() {
		XCTAssertEqual(ConnectionState.nomenclature, IoTNomenclature.all["iot.connection"])
		XCTAssertEqual(RFIDDetection.nomenclature, IoTNomenclature.all["iot.rfid.detection"])
		XCTAssertEqual(SampledRFIDDetection.nomenclature, IoTNomenclature.all["iot.rfid.sample"])
	}

	func testLookupKeysRemainUnambiguous() {
		let keys = IoTNomenclature.all.keys.map { $0.lowercased().filter { $0.isLetter || $0.isNumber } }
		XCTAssertEqual(Set(keys).count, keys.count)
		XCTAssertEqual(IoTNomenclature.iotControl, IoTNomenclature.all["iot.control"])
		XCTAssertEqual(IoTNomenclature.iotFeedback, IoTNomenclature.all["iot.feedback"])
	}
}

extension IoTNomenclatureTests {
	func testConnectionDetailsUseDistinctPresentationKeys() {
		let states: [(ConnectionState, String)] = [
			(.connecting(.establishing), "establishing"),
			(.connecting(.discovering), "discovering"),
			(.connecting(.configuring), "configuring"),
			(.disconnected(ConnectionError(.connectionLost)), "connectionLost"),
			(.disconnected(ConnectionError(.permissionDenied)), "permissionDenied")
		]
		for (state, key) in states {
			XCTAssertEqual(state.stateNomenclature, IoTNomenclature.all["iot.link." + key])
			XCTAssertEqual(state.stateNomenclature.symbol, state.symbol)
		}
	}
}

extension IoTNomenclatureTests {
	func testProgressMatchesConnectingState() {
		let phases: [ConnectionProgress] = [.initiating, .establishing, .discovering, .configuring]
		for phase in phases {
			let state = ConnectionState.connecting(phase)
			XCTAssertEqual(state.stateNomenclature, phase.valueNomenclature)
			XCTAssertEqual(state.presentedValue, phase.presentedValue)
			XCTAssertEqual(state.accessibilityValue, phase.accessibilityValue)
		}
	}

	func testFailuresKeepDiagnosticSeparateFromPresentation() {
		let reasons: [ConnectionError.Reason] = [
			.unavailable, .permissionDenied, .deviceUnavailable, .timedOut,
			.connectionFailed, .incompatibleDevice, .discoveryFailed, .connectionLost
		]
		let source = NSError(domain: "test", code: 42, userInfo: [NSLocalizedDescriptionKey: "private diagnostic"])
		for reason in reasons {
			let failure = ConnectionError(reason, progress: .discovering, underlying: source)
			let state = ConnectionState.disconnected(failure)
			XCTAssertEqual(reason.valueNomenclature, IoTNomenclature.all["iot.link." + reason.rawValue])
			XCTAssertEqual(state.presentedValue, reason.presentedValue)
			XCTAssertEqual(failure.errorDescription, reason.presentedValue)
			XCTAssertEqual(failure.accessibilityValue, reason.presentedValue)
			XCTAssertEqual(failure.diagnostic, "private diagnostic")
			XCTAssertFalse(failure.presentedValue.contains("private diagnostic"))
		}
	}

	func testRadioStateHasDistinctPresentation() {
		let states: [BLERadioState] = [
			.initializing, .resetting, .unsupported, .poweredOff, .permissionDenied, .ready, .scanning
		]
		XCTAssertEqual(Set(states.map(\.presentedValue)).count, states.count)
		for state in states {
			XCTAssertEqual(state.accessibilityValue, state.valueNomenclature.accessibility.accessibilityLabel)
		}
	}

	func testWriteOutcomesRemainDistinct() {
		let results: [BLEWriteResult] = [
			.notSent(.disconnected), .sentOnly, .responseReceived, .error(NSError(domain: "test", code: 1))
		]
		XCTAssertEqual(results.map(\.valueNomenclature), [IoTNomenclature.iotBleNotSent, IoTNomenclature.iotBleSentOnly, IoTNomenclature.iotBleResponseReceived, IoTNomenclature.iotBleWriteError])
		for result in results {
			XCTAssertEqual(result.accessibilityValue, result.presentedValue)
		}
	}
}
