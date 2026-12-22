import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

@SBJStructure
public enum PFPort: UInt8, CaseIterable, Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	case A = 0
	case B = 1

	public static let ANomenclature = SBJNomenclature(title: "Port A")
	public static let BNomenclature = SBJNomenclature(title: "Port B")

	public init() { self = .A }

	public var description: String {
		switch self {
		case .A: "A"
		case .B: "B"
		}
	}
}

@SBJStructure
public enum PFMode: UInt8, CaseIterable, Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	case combo = 0
	case single = 1
	// TODO: lineOfSight (combo on repeat)


	public init() { self = .combo }

	public var description: String {
		switch self {
		case .combo: "combo"
		case .single: "single"
		}
	}
}

@SBJStructure
public struct PFCommand: Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	public static let channelRange = 1...4

	@SBJInteger(range: PFCommand.channelRange)
	public let channel: UInt8
	public let port: PFPort
	public let power: Int8
	public let mode: PFMode

	public static let channelNomenclature = SBJNomenclature(title: "Receiver channel", summary: "Logical Power Functions channel.")
	public static let powerNomenclature = SBJNomenclature(title: "Encoded power", summary: "Signed transmitter command; the minimum Int8 value is the coast sentinel.")

	@SBJExclude
	public var packedSize: Int { 4 }

	public init() {
		channel = 1
		port = .A
		power = 0
		mode = .combo
	}

	@SBJExclude
	public var description: String {
		"PFCommand(channel: \(channel), port: \(port), power: \(power), mode: \(mode))"
	}

	public init(
		channel: UInt8 = 1,
		port: PFPort = .A,
		power: Int8 = 0,
		mode: PFMode = .combo
	) {
		self.channel = channel
		self.port = port
		self.power = power
		self.mode = mode
	}

	public init(unpack data: Data, _ cursor: inout Int) throws {
		channel = try .init(unpack: data, &cursor)
		port = try .init(unpack: data, &cursor)
		power = try .init(unpack: data, &cursor)
		mode = try .init(unpack: data, &cursor)
	}

	public func pack(into data: inout Data) {
		channel.pack(into: &data)
		port.pack(into: &data)
		power.pack(into: &data)
		mode.pack(into: &data)
	}
}

@MainActor
public protocol PFTransmitter {
	func transmit(cmd: PFCommand)
	var pfConnectionState: ConnectionState { get }
}

@MainActor
public protocol PFDeviceTransmitter {
	func transmit(port: PFPort, power: Int8)
	var pfConnectionState: ConnectionState { get }
}
