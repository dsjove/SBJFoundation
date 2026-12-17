import Foundation
import SBJLocalization

public struct RFIDDetection: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	public let reader: UInt32
	public let timestampMS: UInt32
	public let id: Data

	public var packedSize: Int {
		reader.packedSize + timestampMS.packedSize + UInt8.packedSize + id.count
	}

	public var description: String {
		"\(reader)-\(timestampMS)-\(id.sbjHexFormat())"
	}

	public init() {
		reader = 0
		timestampMS = 0
		id = .init()
	}

	public init(reader: UInt32, timeStampMS: UInt32 = 0, id: Data) {
		self.reader = reader
		timestampMS = timeStampMS
		self.id = id
	}

	public init(unpack data: Data, _ cursor: inout Int) throws {
		reader = try .init(unpack: data, &cursor)
		timestampMS = try .init(unpack: data, &cursor)
		id = try CountedBytes(unpack: data, &cursor).id
	}

	public func pack(into data: inout Data) {
		reader.pack(into: &data)
		timestampMS.pack(into: &data)
		guard let countedBytes = try? CountedBytes(id) else {
			preconditionFailure("RFID id exceeds CountedBytes wire limit")
		}
		countedBytes.pack(into: &data)
	}
}
