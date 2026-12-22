//
//  CountedBytes.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/22/26.
//

import Foundation
import SBJLocalization
import SBJStructure

// TODO: use ULEB128_u64 for count if the wire protocol ever needs payloads > 255 bytes.
@SBJStructure
public struct CountedBytes: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	public static let maximumByteCount = Int(UInt8.max)
	@SBJData(max: CountedBytes.maximumByteCount)
	public let id: Data

	public static let nomenclature = SBJNomenclature(title: "Counted bytes", summary: "Binary payload with a one-byte wire length.")
	private static let idNomenclature = SBJNomenclature(title: "Payload", summary: "The bytes following the length prefix.")

	private enum CodingKeys: String, CodingKey {
		case id
	}

	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		try self.init(container.decode(Data.self, forKey: .id))
	}
	@SBJExclude
	public var packedSize: Int { UInt8.packedSize + id.count }

	public init() {
		id = Data()
	}

	public init(_ data: Data) throws {
		guard data.count <= Self.maximumByteCount else {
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

	@SBJExclude
	public var description: String {
		id.sbjHexFormat(bytesPerRow: 128)
	}
}
