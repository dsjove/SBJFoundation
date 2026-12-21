import Foundation
import XCTest
import IoTByJove
import IoTFacilities
@testable import IoTAI

@MainActor
private final class Scanner: DeviceScanner {
	var devices: [BLEDevice] = []
	var scanning = false
}

@MainActor
final class FacilityActionsTests: XCTestCase {
	private func snapshot(
		_ system: FacilitySystem,
		canConnect: Bool,
		canDisconnect: Bool,
		canStart: Bool,
		canPause: Bool
	) -> IoTAISnapshot {
		IoTAISnapshot(
			report: system.report(selected: nil),
			facilities: system.repository.facilities.map {
				FacilityManagementTarget(entry: $0, canConnect: canConnect, canDisconnect: canDisconnect)
			},
			canStartDiscovery: canStart,
			canPauseDiscovery: canPause
		)
	}

	func testExactFacilityReferenceAndPermissions() throws {
		let scanner = Scanner()
		let device = BLEDevice(preview: "Panel")
		scanner.devices = [device]
		let repository = FacilityRepository()
		repository.addScanner(scanner) { [InspectionFacility(device: $0, icon: .generic)] }
		let system = FacilitySystem(repository: repository, locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		let current = snapshot(system, canConnect: true, canDisconnect: false, canStart: true, canPause: false)
		let target = try XCTUnwrap(current.facilities.first)
		let arguments = try JSONEncoder().encode([target.status.reference])
		XCTAssertEqual(try current.resolve(.connectFacility, arguments: arguments).action, .connect(target.id))
		XCTAssertThrowsError(try current.resolve(.disconnectFacility, arguments: arguments))
		XCTAssertThrowsError(try current.resolve(.connectFacility, arguments: JSONEncoder().encode([target.status.name])))
		XCTAssertThrowsError(try current.resolve(.connectFacility, arguments: JSONEncoder().encode([target.status.reference, target.status.reference])))
		XCTAssertThrowsError(try current.resolve(.connectFacility, arguments: Data("[]".utf8)))
		XCTAssertFalse(try XCTUnwrap(repository.facilities.first).isActive)
	}

	func testDiscoveryPermissionAndArgumentValidation() throws {
		let system = FacilitySystem(repository: FacilityRepository(), locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		let current = snapshot(system, canConnect: false, canDisconnect: false, canStart: true, canPause: false)
		let empty = Data("[]".utf8)
		XCTAssertEqual(try current.resolve(.startDiscovery, arguments: empty).action, .setScanning(true))
		XCTAssertThrowsError(try current.resolve(.pauseDiscovery, arguments: empty))
		XCTAssertThrowsError(try current.resolve(.allOff, arguments: empty))
		XCTAssertThrowsError(try current.resolve(.startDiscovery, arguments: Data("[1]".utf8)))
		XCTAssertFalse(system.repository.scanning)
	}

	func testRediscoveryInvalidatesReviewEvenWithSameDeviceID() throws {
		let scanner = Scanner()
		let device = BLEDevice(preview: "Panel")
		scanner.devices = [device]
		let repository = FacilityRepository()
		repository.addScanner(scanner) { [InspectionFacility(device: $0, icon: .generic)] }
		let system = FacilitySystem(repository: repository, locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		let first = snapshot(system, canConnect: true, canDisconnect: false, canStart: true, canPause: false)
		let target = try XCTUnwrap(first.facilities.first)
		var review = ReviewState()
		review.update(first)
		let revision = review.revision
		let selection = UUID()
		let args = try JSONEncoder().encode([target.status.reference])
		XCTAssertEqual(try review.resolve(documentID: first.report.sessionID.uuidString, revision: revision, selectionID: selection, command: .connectFacility, arguments: args).1.action, .connect(target.id))

		scanner.devices = []
		repository.refresh()
		scanner.devices = [device]
		repository.refresh()
		let next = snapshot(system, canConnect: true, canDisconnect: false, canStart: true, canPause: false)
		let replacement = try XCTUnwrap(next.facilities.first)
		XCTAssertEqual(target.id, replacement.id)
		XCTAssertNotEqual(target.status.reference, replacement.status.reference)
		review.update(next)
		XCTAssertThrowsError(try review.resolve(documentID: first.report.sessionID.uuidString, revision: revision, selectionID: selection, command: .connectFacility, arguments: args))
		XCTAssertThrowsError(try next.resolve(.connectFacility, arguments: args))
	}

	func testReviewRejectsReplaysAndUnavailableSnapshot() throws {
		let system = FacilitySystem(repository: FacilityRepository(), locations: RFIDLocations(), radio: { "" }, disclose: { _ in false })
		let current = snapshot(system, canConnect: false, canDisconnect: false, canStart: true, canPause: false)
		var review = ReviewState()
		review.update(current)
		let revision = review.revision
		let selection = UUID()
		let request = UUID()
		let arguments = Data("[]".utf8)
		let document = current.report.sessionID.uuidString
		XCTAssertEqual(try review.resolve(documentID: document, revision: revision, selectionID: selection, command: .startDiscovery, arguments: arguments).1.action, .setScanning(true))
		XCTAssertTrue(review.consume(selectionID: selection, requestID: request))
		XCTAssertFalse(review.consume(selectionID: selection, requestID: UUID()))
		XCTAssertFalse(review.consume(selectionID: UUID(), requestID: request))
		XCTAssertThrowsError(try review.resolve(documentID: document, revision: revision, selectionID: selection, command: .startDiscovery, arguments: arguments))
		review.update(nil)
		review.update(current)
		XCTAssertThrowsError(try review.resolve(documentID: document, revision: revision, selectionID: UUID(), command: .startDiscovery, arguments: arguments))
	}

	func testDetachedCommandsRequireAHost() throws {
		let status = IoTAssistantStatus()
		XCTAssertThrowsError(try status.allOff())
		XCTAssertThrowsError(try status.startDiscovery())
		XCTAssertThrowsError(try status.pauseDiscovery())
		XCTAssertThrowsError(try status.connectFacility(reference: "arbitrary"))
		XCTAssertThrowsError(try status.disconnectFacility(reference: "arbitrary"))
	}
}
