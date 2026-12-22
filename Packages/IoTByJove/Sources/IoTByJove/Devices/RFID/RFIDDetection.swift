import Foundation
import SBJLocalization
import SBJStructure

@SBJStructure
public struct RFIDDetection: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable {
	public let reader: UInt32
	public let timestampMS: UInt32
	@SBJData(max: CountedBytes.maximumByteCount)
	@SBJFieldPresentation(exclude: true)
	public let id: Data

	public var hasContent: Bool { !id.isZero }

	private static let readerNomenclature = IoTNomenclature.iotRfidReader
	private static let timestampMSNomenclature = IoTNomenclature.iotRfidTimestamp
	private static let idNomenclature = IoTNomenclature.iotRfidTag
	public static let nomenclature = IoTNomenclature.iotRfidDetection

	@SBJExclude
	public var packedSize: Int {
		reader.packedSize + timestampMS.packedSize + UInt8.packedSize + id.count
	}

	@SBJExclude
	public var description: String {
		"\(reader)-\(timestampMS)-\(id.sbjHexFormat())"
	}

	public init() {
		reader = 0
		timestampMS = 0
		id = .init()
	}

	@SBJDesignatedInit
	public init(
		reader: UInt32,
		timeStampMS: UInt32 = 0,
		id: Data
	) {
		self.reader = reader
		self.timestampMS = timeStampMS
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
