import Foundation

/// Explicit launch-time opt-in; raw payloads can include device data.
struct BLEUARTTrace {
	private static let enabled = ProcessInfo.processInfo.arguments.contains("-BLEUARTTrace")

	static func record(_ message: @autoclosure () -> String) {
		if enabled { print("[BLE UART] " + message()) }
	}

	static func hex(_ bytes: Data) -> String {
		bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
	}
}
