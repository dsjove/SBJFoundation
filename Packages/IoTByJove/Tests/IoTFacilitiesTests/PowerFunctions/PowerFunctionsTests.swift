import Foundation
import XCTest
import IoTByJove
import IoTVendors
import IoTFacilities

@OutputProfile
private enum Train {
	static let drive: PFOutput = .init("Drive", role: .motor(idlePercent: 6.25), ports: [.A])
	static let lamp: PFOutput = .init("Lamp", role: .lighting, ports: [.B])
}

@MainActor
private final class Bridge: PFTransmitter {
	var pfConnectionState: ConnectionState = .connected
	var sent: [PFCommand] = []
	func transmit(cmd: PFCommand) { sent.append(cmd) }
}

@MainActor
final class PowerFunctionsTests: XCTestCase {
	private func train(
		tag: [UInt8] = [1],
		channel: UInt8 = 1,
		outputs: [PFOutput] = Train.outputs
	) throws -> PFInstallation {
		try PFInstallation(
			identity: UUID(), tag: Data(tag), name: "Train",
			channel: channel, mode: .single, outputs: outputs
		)
	}

	func testExactTagsAndScannerLifetime() throws {
		let bridge = Bridge()
		let repo = FacilityRepository()
		let first = try train()
		let second = try train(tag: [1, 0], channel: 2)
		let scanner = try repo.addPowerFunctions(transmitter: bridge, installations: [first, second])
		let sighting = SampledRFIDDetection(rfid: RFIDDetection(reader: 42, id: first.id))
		scanner.consumeRFID(sighting)
		XCTAssertTrue(scanner.devices.isEmpty)
		repo.setScanning(true)
		scanner.consumeRFID(sighting)
		scanner.consumeRFID(sighting)
		scanner.consumeRFID(.init(rfid: .init(reader: 42, id: second.id)))
		repo.refresh()
		XCTAssertEqual(repo.facilities.count, 2)
		let id = try XCTUnwrap(first.installationID)
		let facility = try XCTUnwrap(repo.facilities.first { $0.id.device == id }?.value as? PFFacility)
		XCTAssertEqual(facility.outputs.map(\.role), [.motor(idlePercent: 6.25), .lighting])
		XCTAssertTrue(bridge.sent.isEmpty)
		let motor = try XCTUnwrap(facility.outputs.first)
		motor.control = -6.25
		XCTAssertEqual(bridge.sent, [PFCommand(channel: 1, port: .A, power: -8, mode: .single)])
		XCTAssertEqual(motor.delivery, .completed(.submitted))
		XCTAssertNil(motor.feedback)
		repo.removeScanner(scanner)
		XCTAssertFalse(motor.request(90))
		XCTAssertEqual(bridge.sent.suffix(4).map(\.power), [0, 0, 0, 0])
	}

	func testInversionStopAndLinkLoss() throws {
		let bridge = Bridge()
		let info = try train(outputs: [
			.init("Pair", role: .motor(idlePercent: 10), ports: [.A, .B], inverted: [.B])
		])
		let facility = PFFacility(device: PFDevice(info: info, transmitter: bridge))
		let drive = try XCTUnwrap(facility.outputs.first)
		drive.control = 100
		drive.control = 5
		facility.fullStop()
		bridge.pfConnectionState = .disconnected()
		XCTAssertFalse(drive.request(50))
		XCTAssertEqual(bridge.sent.map(\.power), [127, -127, 0, 0, 0, 0])
	}

	func testInvalidProfilesFailBeforeDiscovery() throws {
		XCTAssertThrowsError(try train(tag: [0]))
		XCTAssertThrowsError(try train(channel: 5))
		XCTAssertThrowsError(try train(outputs: [Train.drive, Train.drive]))
		let repo = FacilityRepository()
		XCTAssertThrowsError(try repo.addPowerFunctions(transmitter: Bridge(), installations: [train(), train(channel: 2)]))
		XCTAssertThrowsError(try repo.addPowerFunctions(transmitter: Bridge(), installations: [train(), train(tag: [2])]))
		XCTAssertTrue(repo.scanners.isEmpty)
	}
}
