//
//  CircuitCube.swift
//  IoTByJove
//
//  Created by David Giovannini on 12/11/22.
//

import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

@MainActor
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class CircuitCube {
	private struct Component: DeviceComponent {
		let rawValue: UInt8 = 0x6e
	}

	private struct Category: DeviceCategory {
		let rawValue: UInt8 = 0x40
	}

	public static let Service = BLEServiceIdentity(
		baseAddress: DeviceAddress(
			component: Component(),
			category: Category(),
			subCategory: EmptySubCategory(),
			channel: UARTChannel.duplex
		),
		identifier: "b5a3f393e0a9e50e24dcca9e".sbjHexToData()!,
		name: "Circuit Cube"
	)
	private let device: BLEDevice
	private let uart: BLEUART
	private var sessionGeneration = UUID()
	private var renameGeneration: UUID?
	private var renaming: Bool { renameGeneration != nil }
	private var readWaiters: [CheckedContinuation<Void, Never>] = []
	private let traceNames = ProcessInfo.processInfo.arguments.contains("-CubeNameTrace")
	// Name storage and readback are slower operations than ordinary power traffic.
	private static let nameTimeout = 500
	public var names: DeviceNames { device.names }

	public var id: UUID { device.id }
	public var connectionState: ConnectionState { device.connectionState }

	public nonisolated static var nomenclature: SBJNomenclature { CircuitCubeNomenclature.cubeDevice }
	public static let namesNomenclature = DeviceNames.nomenclature
	public static let connectionStateNomenclature = IoTNomenclature.iotConnection
	public static let powerDeliveryNomenclature = #SBJAutoNomenclature(summary: "Configured UART exchange strategy, not measured output.")

	public static let connectNomenclature = IoTNomenclature.iotConnect
	public static let disconnectNomenclature = IoTNomenclature.iotDisconnect

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		switch method.sourceName {
		case "connect", "disconnect": .externalCommand
		default: .unspecified
		}
	}

	public convenience init(device: BLEDevice, powerDelivery: PowerDelivery = .paced) {
		self.init(device: device, broadcaster: device, powerDelivery: powerDelivery)
	}

	init(
		device: BLEDevice,
		broadcaster: any BLECharacteristicAccess,
		powerDelivery: PowerDelivery
	) {
		self.device = device
		self.powerDelivery = powerDelivery
		let command = Self.Service.baseAddress.apply(channel: UARTChannel.tx)
		let response = Self.Service.baseAddress.apply(channel: UARTChannel.rx)
		device.registerCharacteristicNomenclature(CircuitCubeNomenclature.cubeUARTCommand, for: command)
		device.registerCharacteristicNomenclature(CircuitCubeNomenclature.cubeUARTResponse, for: response)
		uart = BLEUART(command, response, broadcaster)
	}

	public func connect() {
		sessionGeneration = UUID()
		renameGeneration = nil
		resumeReadWaiters()
		names.setAPI(read: { [weak self] in
			guard let self, await self.waitForNameWrite() else { return nil }
			let value = await self.readName(trace: false)
			return self.device.connectionState == .connected ? value : nil
		}, write: { [weak self] value in
			guard let self else { return .unverified(observed: nil, writeError: "Device unavailable.") }
			return await self.renameWire(value)
		})
		device.connect()
		uart.connect()
	}

	public func disconnect() {
		sessionGeneration = UUID()
		renameGeneration = nil
		resumeReadWaiters()
		names.setAPI()
		uart.disconnect()
		device.disconnect()
	}

	/// Keep the field-tested response window unless the caller opts into R3 §1.
	@SBJStructure
	public enum PowerDelivery: Sendable {
		case paced
		case writeOnly

		public static let pacedNomenclature = #SBJAutoNomenclature(summary: "Wait for feedback through the UART exchange.")
		public static let writeOnlyNomenclature = #SBJAutoNomenclature(summary: "Use the transport write completion without waiting for feedback.")
	}

	public let powerDelivery: PowerDelivery

	nonisolated static func voltage(_ bytes: Data) -> Double? {
		guard let text = String(data: bytes, encoding: .ascii) else { return nil }
		let value = text.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n\0"))
		guard value.utf8.allSatisfy({ $0 == 46 || (48...57).contains($0) }),
			let volts = Double(value), volts.isFinite else { return nil }
		return volts
	}

	public func battery() async -> Double? {
		guard await waitForNameWrite() else { return nil }
		let result = await uart.exchange(Data("b".utf8), expectation: .matching { Self.voltage($0) != nil })
		guard case .response(let bytes) = result, !Task.isCancelled else { return nil }
		return Self.voltage(bytes).map { $0 / 4.2 }
	}

	/// R3 §3. Normalize a proposed name to 1–20 supported ASCII bytes.
	public nonisolated static func makeNameValid(_ name: String) -> String? {
		let filtered = String(decoding: name.utf8.filter(isNameByte), as: UTF8.self)
			.trimmingCharacters(in: .whitespacesAndNewlines)
		let limited = String(filtered.prefix(20)).trimmingCharacters(in: .whitespacesAndNewlines)
		return limited.isEmpty ? nil : limited
	}

	private nonisolated static func isNameByte(_ byte: UInt8) -> Bool {
		switch byte {
		case 65...90, 97...122, 48...57, 32, 45, 95: true
		default: false
		}
	}

	static func nameCommand(_ name: String) -> Data {
		Data("n\(name)\r\n".utf8)
	}

	nonisolated static func decodedName(_ data: Data) -> String? {
		guard let text = String(data: data, encoding: .ascii) else { return nil }
		let value = text.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n\0"))
		// Readback is evidence, not an editable draft. Preserve valid device bytes.
		guard (1...20).contains(value.utf8.count), value.utf8.contains(where: { $0 != 32 }),
			value.utf8.allSatisfy(isNameByte) else { return nil }
		return value
	}

	private func readName(trace: Bool) async -> String? {
		if trace { traceName("TX 6E 3F") }
		let result = await uart.exchange(Data("n?".utf8), timeout: Self.nameTimeout, expectation: .matching { Self.decodedName($0) != nil }, submissionTimeout: 1_000)
		if trace { traceReply(result) }
		guard case .response(let bytes) = result, !Task.isCancelled else { return nil }
		return Self.decodedName(bytes)
	}

	public func name() async -> String { await names.readAPIName() ?? "" }

	public typealias RenameResult = APINameWriteResult

	public func name(set name: String = "") async -> Bool {
		await rename(name).isVerified
	}

	public func rename(_ name: String) async -> RenameResult {
		guard device.connectionState == .connected else {
			return .unverified(observed: nil, writeError: "Device is not connected.")
		}
		return await names.writeAPIName(name)
	}

	/// The UART queue serializes individual messages, not multi-message vendor
	/// operations. Defer new telemetry/name reads until rename verification ends.
	private func waitForNameWrite() async -> Bool {
		guard device.connectionState == .connected, !Task.isCancelled else { return false }
		let generation = sessionGeneration
		while renaming {
			await withCheckedContinuation { continuation in
				readWaiters.append(continuation)
			}
			guard generation == sessionGeneration, !Task.isCancelled else { return false }
		}
		return generation == sessionGeneration && device.connectionState == .connected && !Task.isCancelled
	}

	private func resumeReadWaiters() {
		let pending = readWaiters
		readWaiters.removeAll()
		for waiter in pending { waiter.resume() }
	}

	private func traceName(_ message: String) {
		if traceNames { print("[CircuitCube name] \(message)") }
	}

	private func traceReply(_ result: BLEUARTOutcome) {
		if case .response(let bytes) = result {
			traceName("RX " + bytes.map { String(format: "%02X", $0) }.joined(separator: " "))
		} else {
			traceName("RX \(result)")
		}
	}

	private func renameWire(_ name: String) async -> RenameResult {
		guard let name = Self.makeNameValid(name) else { return .invalidName }
		guard device.connectionState == .connected, !renaming, !Task.isCancelled else {
			return .unverified(observed: nil, writeError: "Name write unavailable, busy or cancelled.")
		}
		let command = Self.nameCommand(name)
		let generation = sessionGeneration
		renameGeneration = generation
		defer {
			if renameGeneration == generation {
				renameGeneration = nil
				resumeReadWaiters()
			}
		}
		traceName("TX " + command.map { String(format: "%02X", $0) }.joined(separator: " "))
		// Restore the earliest corrected rename path: retain the complete reply,
		// even when its format is unexpected. Only readback establishes success.
		let result = await uart.exchange(command, timeout: Self.nameTimeout, expectation: .feedback, submissionTimeout: 1_000)
		traceReply(result)
		guard !Task.isCancelled, generation == sessionGeneration, device.connectionState == .connected else {
			return .unverified(observed: nil, writeError: Self.renameWriteError(result))
		}
		let verification = await Self.verifyRename(name, after: result, intervals: [.zero, .milliseconds(200), .milliseconds(400), .milliseconds(800)]) {
			guard generation == self.sessionGeneration, self.device.connectionState == .connected, !Task.isCancelled else { return nil }
			let stored = await self.readName(trace: true)
			self.traceName("Readback: \(stored ?? "<no valid name>")")
			return stored
		}
		guard generation == sessionGeneration, device.connectionState == .connected, !Task.isCancelled else {
			return .unverified(observed: nil, writeError: Self.renameWriteError(result))
		}
		traceName("Result: \(verification)")
		return verification
	}

	/// R3 specifies a one-byte status. Accept a binary or ASCII status with
	/// optional line framing; the independent name query remains authoritative.
	nonisolated static func renameStatus(_ bytes: Data) -> UInt8? {
		guard let first = bytes.first,
			bytes.dropFirst().allSatisfy({ $0 == 13 || $0 == 10 }) else { return nil }
		switch first {
		case 0, 48: return 0
		case 1, 49: return 1
		default: return nil
		}
	}

	private static func renameWriteError(_ outcome: BLEUARTOutcome) -> String? {
		switch outcome {
		case .response(let bytes):
			if let status = Self.renameStatus(bytes) {
				return status == 0 ? nil : "Device rejected the rename (status 1)."
			}
			return "Unexpected rename response: " + bytes.sbjHexFormat()
		case .timedOut:
			return "Rename acknowledgement timed out."
		case .writeFailed(.submissionTimedOut):
			return "BLE write submission was not confirmed before its deadline."
		case .writeFailed(let failure):
			return "BLE write failed: \(failure)"
		default:
			return "Rename exchange: \(outcome)"
		}
	}

	static func verifyRename(
		_ name: String,
		after result: BLEUARTOutcome,
		intervals: [Duration],
		read: @MainActor () async -> String?
	) async -> RenameResult {
		let writeError = renameWriteError(result)
		// A write error is not proof the name was unchanged. Verify while the
		// session is available, preserving the write diagnostic on failure.
		// Never retry the write itself.
		var lastObserved: String?
		for interval in intervals {
			guard !Task.isCancelled else { return .unverified(observed: nil, writeError: writeError) }
			if interval > .zero {
				do { try await Task.sleep(for: interval) }
				catch { return .unverified(observed: nil, writeError: writeError) }
			}
			if let stored = await read() {
				guard !Task.isCancelled else { return .unverified(observed: nil, writeError: writeError) }
				if stored == name { return .verified(stored) }
				lastObserved = stored
			}
		}
		return .unverified(observed: lastObserved, writeError: writeError)
	}

	@SBJStructure
	public enum Port: String, CaseIterable, Sendable {
		case a
		case b
		case c

		public static let aNomenclature = CircuitCubeNomenclature.cubePortA
		public static let bNomenclature = CircuitCubeNomenclature.cubePortB
		public static let cNomenclature = CircuitCubeNomenclature.cubePortC
	}

	public func power(
		set value: Int16,
		on port: Port,
		dropKey: String? = nil
	) async {
		await power(set: [port: value], dropKey: dropKey)
	}

	public func power(
		set value: Int16,
		on ports: [Port],
		dropKey: String? = nil
	) async {
		await power(
			set: ports.reduce(into: [:]) { $0[$1] = value },
			dropKey: dropKey
		)
	}

	public func power(set values: [Port: Int16], dropKey: String? = nil) async {
		requestPower(values, dropKey: dropKey)
	}

	/// Enqueue in caller order without spawning a task or waiting for feedback.
	/// A matching key replaces only a waiting request on this UART.
	public func requestPower(_ values: [Port: Int16], dropKey: String? = nil) {
		requestPower(values, dropKey: dropKey, completion: nil)
	}

	/// Transport completion is independent of measured power.
	public func requestPower(
		_ values: [Port: Int16],
		dropKey: String?,
		completion: (@MainActor (BLEUARTOutcome) -> Void)?
	) {
		let expectation: BLEUARTExpectation = powerDelivery == .writeOnly ? .writeOnly : .feedback
		uart.submit(Self.powerCommand(values), dropKey: dropKey, expectation: expectation, completion: completion)
	}

	/// Accepted encoded motor command range before the UART format is applied.
	public nonisolated static let powerRange: ClosedRange<Int16> = -255...255

	static func powerCommand(_ values: [Port: Int16]) -> Data? {
		let cmd = values.reduce("") {
			let node = String(format: "%+04d\($1.key.rawValue)", $1.value.clamped(to: powerRange))
			return $0 + node
		}
		return cmd.data(using: .ascii)
	}

	public func allOff() async -> Bool {
		// The legacy stop exchange is separate from R3 port commands.
		// Preserve the hardware-tested leading status byte, including longer replies.
		await uart.call(Data("0".utf8)) { $0.first == 0 } ?? false
	}
}
