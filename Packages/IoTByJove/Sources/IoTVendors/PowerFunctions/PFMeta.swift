import Foundation
import IoTByJove

public protocol PFMeta {
	var id: Data { get }
	var installationID: UUID? { get }
	var reportedName: String? { get }
	var channel: UInt8 { get } // 1...4
	var mode: PFMode { get }
	var timeout: TimeInterval { get }
}

public extension PFMeta {
	var installationID: UUID? { nil }
	var reportedName: String? { nil }
}
