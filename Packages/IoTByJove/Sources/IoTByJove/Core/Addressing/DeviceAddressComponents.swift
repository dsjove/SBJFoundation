import Foundation
import SBJStructure

public protocol DeviceComponent: CustomStringConvertible {
	var rawValue: UInt8 { get }
}

public extension DeviceComponent {
	var bitValue: UInt32 {
		UInt32(rawValue) << 24
	}

	var description: String {
		rawValue.description
	}
}

@SBJStructure
public struct EmptyComponent: DeviceComponent {
	public let rawValue: UInt8
	public init(_ v: UInt8 = 0x00) {rawValue = v}
}

public protocol DeviceCategory: CustomStringConvertible {
	var rawValue: UInt8 { get }
}

public extension DeviceCategory {
	var bitValue: UInt32 {
		UInt32(rawValue) << 16
	}

	var description: String {
		rawValue.description
	}
}

@SBJStructure
public struct EmptyCategory: DeviceCategory {
	public let rawValue: UInt8
	public init(_ v: UInt8 = 0x00) {rawValue = v}
}

public protocol DeviceSubcategory: CustomStringConvertible {
	var rawValue: UInt8 { get }
}

public extension DeviceSubcategory {
	var bitValue: UInt32 {
		UInt32(rawValue) << 8
	}

	var description: String {
		rawValue.description
	}
}

@SBJStructure
public struct EmptySubCategory: DeviceSubcategory {
	public let rawValue: UInt8
	public init(_ v: UInt8 = 0x00) {rawValue = v}
}

public protocol DeviceChannel: CustomStringConvertible {
	var rawValue: UInt8 { get }
}

public extension DeviceChannel {
	var bitValue: UInt32 {
		UInt32(rawValue) << 0
	}

	var description: String {
		rawValue.description
	}
}

/// Property and UART channel codes overlap and have distinct meanings.
@SBJStructure
public enum PropertyChannel: UInt8, DeviceChannel {
	case property = 0
	case control = 1
	case feedback = 2

	public var description: String {
		switch self {
		case .property:
			return "P"
		case .control:
			return "C"
		case .feedback:
			return "F"
		}
	}
}

@SBJStructure
public enum UARTChannel: UInt8, DeviceChannel {
	case duplex = 1
	case tx = 2
	case rx = 3

	public var description: String {
		switch self {
		case .duplex:
			return "Duplex"
		case .tx:
			return "TX"
		case .rx:
			return "RX"
		}
	}
}
