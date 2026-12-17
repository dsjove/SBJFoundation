//
//  CircuitCube.swift
//  IoTByJove
//
//  Created by David Giovannini on 12/11/22.
//

import Foundation
import IoTByJove
import SBJLocalization

@MainActor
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

	public var id: UUID { device.id }

	public init(device: BLEDevice) {
		self.device = device
		uart = BLEUART(
			Self.Service.baseAddress.apply(channel: UARTChannel.tx),
			Self.Service.baseAddress.apply(channel: UARTChannel.rx),
			device
		)
	}

	public func connect() {
		device.connect()
		uart.connect()
	}

	public func disconnect() {
		uart.disconnect()
		device.disconnect()
	}

	/// Keep the field-tested response window unless the caller opts into R3 §1.
	public enum PowerDelivery: Sendable {
		case paced
		case writeOnly
	}

	public var powerDelivery: PowerDelivery = .paced

	nonisolated static func voltage(_ bytes: Data) -> Double? {
		guard let text = String(data: bytes, encoding: .ascii) else { return nil }
		let value = text.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n\0"))
		guard value.utf8.allSatisfy({ $0 == 46 || (48...57).contains($0) }),
			let volts = Double(value), volts.isFinite else { return nil }
		return volts
	}

	public func battery() async -> Double? {
		let result = await uart.exchange(Data("b".utf8), expectation: .matching { Self.voltage($0) != nil })
		guard case .response(let bytes) = result, !Task.isCancelled else { return nil }
		return Self.voltage(bytes).map { $0 / 4.2 }
	}

	/// R3 §3. A valid name uses one ASCII byte per character.
	public nonisolated static func isValidName(_ name: String) -> Bool {
		(1...20).contains(name.utf8.count) && name.utf8.contains(where: { $0 != 32 }) &&
			name.utf8.allSatisfy { byte in
				switch byte {
				case 65...90, 97...122, 48...57, 32, 45, 95: true
				default: false
				}
			}
	}

	static func nameCommand(_ name: String) -> Data? {
		guard isValidName(name) else { return nil }
		return Data("n\(name)\r\n".utf8)
	}

	nonisolated static func decodedName(_ data: Data) -> String? {
		guard let text = String(data: data, encoding: .ascii) else { return nil }
		let value = text.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n\0"))
		return isValidName(value) ? value : nil
	}

	private func readName() async -> String? {
		let result = await uart.exchange(Data("n?".utf8), expectation: .matching { Self.decodedName($0) != nil })
		guard case .response(let bytes) = result, !Task.isCancelled else { return nil }
		return Self.decodedName(bytes)
	}

	public func name() async -> String {
		guard let value = await readName(), device.connectionState == .connected else { return "" }
		device.name = value
		return value
	}

	public enum RenameResult: Equatable, Sendable {
		case verified
		case invalidName
		case rejected
		case unconfirmed
		case mismatch(String)
	}

	public func name(set name: String = "") async -> Bool {
		await rename(name) == .verified
	}

	public func rename(_ name: String) async -> RenameResult {
		guard let command = Self.nameCommand(name) else { return .invalidName }
		guard device.connectionState == .connected else { return .unconfirmed }
		let result = await uart.exchange(command, expectation: .matching { $0.count == 1 })
		guard !Task.isCancelled, device.connectionState == .connected else { return .unconfirmed }
		let verification = await Self.verifyRename(name, after: result) { await self.readName() }
		guard device.connectionState == .connected, !Task.isCancelled else { return .unconfirmed }
		if verification == .verified { device.name = name }
		return verification
	}

	static func verifyRename(
		_ name: String,
		after result: BLEUARTOutcome,
		read: @MainActor () async -> String?
	) async -> RenameResult {
		switch result {
		case .response(let bytes):
			if bytes == Data([1]) { return .rejected }
			guard bytes == Data([0]) else { return .unconfirmed }
		case .timedOut:
			break
		default:
			return .unconfirmed
		}
		guard let stored = await read() else { return .unconfirmed }
		return stored == name ? .verified : .mismatch(stored)
	}

	public enum Port: String, Sendable {
		case a
		case b
		case c
	}

	public func power(set value: Int16, on port: Port, dropKey: String? = nil) async {
		await power(set: [port: value], dropKey: dropKey)
	}

	public func power(set value: Int16, on ports: [Port], dropKey: String? = nil) async {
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
		let expectation: BLEUARTExpectation = powerDelivery == .writeOnly ? .writeOnly : .feedback
		uart.submit(Self.powerCommand(values), dropKey: dropKey, expectation: expectation)
	}

	static func powerCommand(_ values: [Port: Int16]) -> Data? {
		let cmd = values.reduce("") {
			let node = String(format: "%+04d\($1.key.rawValue)", $1.value.clamped(to: -255...255))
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
