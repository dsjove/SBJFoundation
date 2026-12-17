//
//  CountedBytes.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/22/26.
//

import Foundation
import SBJLocalization

// TODO: use ULEB128_u64 for count if the wire protocol ever needs payloads > 255 bytes.
public struct CountedBytes: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	public let id: Data

	private enum CodingKeys: String, CodingKey {
		case id
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(container.decode(Data.self, forKey: .id))
	}
	public var packedSize: Int { UInt8.packedSize + id.count }

	public init() {
		id = Data()
	}

	public init(_ data: Data) throws {
		guard data.count <= Int(UInt8.max) else {
			throw IoTSerializeError.invalidDataLength
		}
		id = data
	}

	public init(unpack data: Data, _ cursor: inout Int) throws {
		let count = Int(try UInt8(unpack: data, &cursor))
		guard cursor >= 0, cursor <= data.count, count <= data.count - cursor else {
			throw IoTSerializeError.invalidDataLength
		}
		id = Data(data.dropFirst(cursor).prefix(count))
		cursor += count
	}

	public func pack(into data: inout Data) {
		UInt8(id.count).pack(into: &data)
		data.append(id)
	}

	public var description: String {
		id.sbjHexFormat(bytesPerRow: 128)
	}
}
