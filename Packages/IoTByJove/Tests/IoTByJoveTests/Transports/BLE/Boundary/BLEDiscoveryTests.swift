import Foundation
import XCTest
@testable import IoTByJove

@MainActor
final class BLEDiscoveryTests: XCTestCase {
	private var service: BLEServiceID {
		BLEServiceID(BLEServiceIdentity(name: "Fixture"))
	}

	func testStopSuppressesAlreadyQueuedDiscovery() async throws {
		let discovery = BLEDiscovery(services: [service], transport: nil)
		discovery.receive = {
			if case .publish(.discovered) = $0 { XCTFail("Published after stop") }
		}
		discovery.setScanning(true)
		let scan = try XCTUnwrap(discovery.requested)
		let event = BLEEvent.discovered(scan, peripheral: UUID(), service: service, advertisedName: "Old")
		XCTAssertTrue(discovery.port.submit(.event(event)))
		discovery.setScanning(false)
		await discovery.finish()
		XCTAssertNil(discovery.requested)
	}

	func testRepeatedStartIsIdempotentAndWrongServiceIsFiltered() async throws {
		let discovery = BLEDiscovery(services: [service], transport: nil)
		var starts = 0
		var names: [String] = []
		discovery.receive = { output in
			switch output {
			case .perform(.startScan): starts += 1
			case .publish(.discovered(_, _, _, let name?, _)): names.append(name)
			default: break
			}
		}
		discovery.setScanning(true)
		let scan = try XCTUnwrap(discovery.requested)
		discovery.setScanning(true)
		XCTAssertEqual(discovery.requested, scan)
		let id = UUID()
		let other = BLEServiceID(BLEServiceIdentity(name: "Other"))
		for (identity, name) in [(other, "Wrong"), (service, "First"), (service, "Updated")] {
			let event = BLEEvent.discovered(scan, peripheral: id, service: identity, advertisedName: name)
			XCTAssertTrue(discovery.port.submit(.event(event)))
		}
		await discovery.finish()
		XCTAssertEqual(starts, 1)
		XCTAssertEqual(names, ["First", "Updated"])
	}

	func testRestartReadmitsSamePeripheralOnlyForCurrentGeneration() async throws {
		let discovery = BLEDiscovery(services: [service], transport: nil)
		var names: [String] = []
		discovery.receive = { output in
			if case .publish(.discovered(_, _, _, let name?, _)) = output {
				names.append(name)
			}
		}
		let id = UUID()
		discovery.setScanning(true)
		let first = try XCTUnwrap(discovery.requested)
		let old = BLEEvent.discovered(first, peripheral: id, service: service, advertisedName: "Old")
		XCTAssertTrue(discovery.port.submit(.event(old)))
		discovery.setScanning(false)
		discovery.setScanning(true)
		let next = try XCTUnwrap(discovery.requested)
		XCTAssertNotEqual(first, next)
		let fresh = BLEEvent.discovered(next, peripheral: id, service: service, advertisedName: "New")
		XCTAssertTrue(discovery.port.submit(.event(old)))
		XCTAssertTrue(discovery.port.submit(.event(fresh)))
		await discovery.finish()
		XCTAssertEqual(names, ["New"])
	}
}
