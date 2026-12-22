import Foundation
import XCTest
import IoTByJove
import IoTVendors
import IoTFacilities

@OutputProfile
private enum EquipmentProfile {
	static let drive: PFOutput = .init("Drive", role: .motor(idlePercent: 6.25), ports: [.A], inverted: [])
	static let lamp: PFOutput = .init("Lamp", role: .lighting, ports: [.B], inverted: [])
}

@MainActor
private final class Bridge: PFTransmitter {
	var pfConnectionState: ConnectionState = .connected
	var sent: [PFCommand] = []
	func transmit(cmd: PFCommand) { sent.append(cmd) }
}

@MainActor
final class PowerFunctionsTests: XCTestCase {
	private func installation(
		tag: [UInt8] = [1],
		channel: UInt8 = 1,
		outputs: [PFOutput] = EquipmentProfile.outputs
	) throws -> PFInstallation {
		try PFInstallation(
			identity: UUID(),
			tag: Data(tag),
			name: "Panel",
			channel: channel,
			mode: .single,
			timeout: 0,
			outputs: outputs
		)
	}

	func testExactTagsAndScannerLifetime() throws {
		let bridge = Bridge()
		let repo = FacilityRepository()
		let first = try installation()
		let second = try installation(tag: [1, 0], channel: 2)
		let scanner = try repo.addPowerFunctions(transmitter: bridge, installations: [first, second])
		let sighting = SampledRFIDDetection(
			date: Date(timeIntervalSince1970: 1_000),
			count: 1,
			anotherRound: true,
			rfid: RFIDDetection(reader: 42, timeStampMS: 0, id: first.id)
		)
		scanner.consumeRFID(sighting)
		XCTAssertTrue(scanner.devices.isEmpty)
		repo.setScanning(true)
		scanner.consumeRFID(sighting)
		scanner.consumeRFID(sighting)
		scanner.consumeRFID(.init(date: Date(timeIntervalSince1970: 1_000), count: 1, anotherRound: true, rfid: .init(reader: 42, timeStampMS: 0, id: second.id)))
		repo.refresh()
		XCTAssertEqual(repo.facilities.count, 2)
		let id = try XCTUnwrap(first.installationID)
		let facility = try XCTUnwrap(repo.facilities.first { $0.id.device == id }?.facility as? PowerFunctionsFacility)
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
		let info = try installation(outputs: [
			.init("Pair", role: .motor(idlePercent: 10), ports: [.A, .B], inverted: [.B])
		])
		let facility = PowerFunctionsFacility(device: PFDevice(info: info, transmitter: bridge))
		let drive = try XCTUnwrap(facility.outputs.first)
		drive.control = 100
		drive.control = 5
		facility.fullStop()
		bridge.pfConnectionState = .disconnected(nil)
		XCTAssertFalse(drive.request(50))
		XCTAssertEqual(bridge.sent.map(\.power), [127, -127, 0, 0, 0, 0])
	}

	func testInvalidProfilesFailBeforeDiscovery() throws {
		XCTAssertThrowsError(try installation(tag: [0]))
		XCTAssertThrowsError(try installation(channel: 5))
		XCTAssertThrowsError(try installation(outputs: [EquipmentProfile.drive, EquipmentProfile.drive]))
		let repo = FacilityRepository()
		XCTAssertThrowsError(try repo.addPowerFunctions(transmitter: Bridge(), installations: [installation(), installation(channel: 2)]))
		XCTAssertThrowsError(try repo.addPowerFunctions(transmitter: Bridge(), installations: [installation(), installation(tag: [2])]))
		XCTAssertTrue(repo.scanners.isEmpty)
	}
}
