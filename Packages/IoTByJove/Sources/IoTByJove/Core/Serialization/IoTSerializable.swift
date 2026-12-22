//
//  IoTSerializable.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25.
//

import Foundation
import SBJStructure
import Network

@SBJStructure
public enum IoTSerializeError: Error, Equatable {
	case invalidDataLength
	case invalidRawValue
}

public protocol IoTPackable {
	func pack(into data: inout Data)
	var packedSize: Int { get }
}

public extension IoTPackable {
	func pack() -> Data {
		var data = Data(capacity: packedSize)
		pack(into: &data)
		return data
	}
}

public protocol IoTUnpackable {
	init(unpack data: Data, _ cursor: inout Int) throws
}

public extension IoTUnpackable {
	init(unpack data: Data) throws {
		var cursor = 0
		try self.init(unpack: data, &cursor)
	}
}

public typealias IoTSerializable = IoTPackable & IoTUnpackable

extension UInt8: IoTSerializable {}
extension Int8: IoTSerializable {}
extension UInt16: IoTSerializable {}
extension Int16: IoTSerializable {}
extension UInt32: IoTSerializable {}
extension Int32: IoTSerializable {}
extension UInt64: IoTSerializable {}
extension Int64: IoTSerializable {}


public extension FixedWidthInteger {
	var packedSize: Int { Self.packedSize }

	static var packedSize: Int { MemoryLayout<Self>.size }

	init(unpack data: Data, _ cursor: inout Int) throws {
		let size = Self.packedSize
		guard cursor >= 0, cursor <= data.count, size <= data.count - cursor else {
			throw IoTSerializeError.invalidDataLength
		}

		// Binary payloads are byte streams; cursor offsets are not guaranteed to be naturally aligned.
		let encoded: Self = data.withUnsafeBytes { bytes in
			bytes.loadUnaligned(fromByteOffset: cursor, as: Self.self)
		}
		self = Self(littleEndian: encoded)
		cursor += size
	}

	func pack(into data: inout Data) {
		var value = littleEndian
		withUnsafeBytes(of: &value) { bytes in
			data.append(contentsOf: bytes)
		}
	}
}

extension Bool: IoTSerializable {
	public var packedSize: Int { Self.packedSize }
	public static var packedSize: Int { UInt8.packedSize }

	public init(unpack data: Data, _ cursor: inout Int) throws {
		self = try UInt8(unpack: data, &cursor) != 0
	}

	public func pack(into data: inout Data) {
		UInt8(self ? 1 : 0).pack(into: &data)
	}
}

extension IPv4Address: IoTSerializable {
	public init() {
		self.init("0.0.0.0")!
	}

	public var packedSize: Int { Self.packedSize }
	public static var packedSize: Int { 4 }

	public func pack(into data: inout Data) {
		data.append(rawValue)
	}

	public init(unpack data: Data, _ cursor: inout Int) throws {
		let size = Self.packedSize
		guard cursor >= 0, cursor <= data.count, size <= data.count - cursor else {
			throw IoTSerializeError.invalidDataLength
		}
		let bytes = Data(data.dropFirst(cursor).prefix(size))
		guard let instance = IPv4Address(bytes) else {
			throw IoTSerializeError.invalidDataLength
		}
		self = instance
		cursor += size
	}
}

public extension IoTUnpackable where Self: RawRepresentable, Self.RawValue: IoTUnpackable {
	init(unpack data: Data, _ cursor: inout Int) throws {
		let value = try Self.RawValue(unpack: data, &cursor)
		guard let found = Self(rawValue: value) else {
			throw IoTSerializeError.invalidRawValue
		}
		self = found
	}
}

public extension IoTPackable where Self: RawRepresentable, Self.RawValue: IoTPackable {
	var packedSize: Int { rawValue.packedSize }

	func pack(into data: inout Data) {
		rawValue.pack(into: &data)
	}
}
