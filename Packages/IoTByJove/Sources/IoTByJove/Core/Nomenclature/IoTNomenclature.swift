import SBJLocalization

/// Stable keys for host controls, accessibility and optional help registration.
public enum IoTNomenclature: SBJNomenclatureSet {
	public static let all: [String: SBJNomenclature] = [
		"iot.scan": .init(title: "Scan", summary: "Look for nearby devices.", symbol: .system("magnifyingglass")),
		"iot.pauseScan": .init(title: "Pause Scan", summary: "Stop looking for nearby devices.", symbol: .system("pause.fill")),
		"iot.resetScan": .init(title: "Reset scanner", summary: "Disconnect all devices and restart discovery.", symbol: .system("arrow.clockwise")),
		"iot.scanPaused": .init(title: "Scan paused"),
		"iot.cancelConnection": .init(title: "Cancel", summary: "Cancel the connection attempt."),
		"iot.link.progress": .init(title: "Connection progress"),
		"iot.link.reason": .init(title: "Failure reason"),
		"iot.link.failure": .init(title: "Connection error"),
		"iot.ble.radio": .init(title: "Bluetooth"),
		"iot.ble.initializing": .init(title: "Starting Bluetooth"),
		"iot.ble.resetting": .init(title: "Bluetooth is resetting"),
		"iot.ble.unsupported": .init(title: "Bluetooth unavailable on this device"),
		"iot.ble.poweredOff": .init(title: "Bluetooth is off"),
		"iot.ble.ready": .init(title: "Bluetooth ready"),
		"iot.ble.scanning": .init(title: "Scanning for devices"),
		"iot.ble.service": .init(title: "Bluetooth service"),
		"iot.ble.write": .init(title: "Write result"),
		"iot.ble.notSent": .init(title: "Not sent"),
		"iot.ble.sentOnly": .init(title: "Sent", summary: "No response was confirmed."),
		"iot.ble.responseReceived": .init(title: "Response received", summary: "A response does not confirm the physical output."),
		"iot.ble.writeError": .init(title: "Write failed"),
		"iot.connect": .init(title: "Connect", summary: "Open a connection to the selected device."),
		"iot.disconnect": .init(title: "Disconnect", summary: "Close the connection to the selected device."),
		"iot.connection": .init(title: "Connection state", summary: "The current connection to the device."),
		"iot.disconnected": .init(title: "Disconnected", symbol: ConnectionState.disconnected().symbol),
		"iot.connecting": .init(title: "Connecting", symbol: ConnectionState.connecting().symbol),
		"iot.connected": .init(title: "Connected", symbol: ConnectionState.connected.symbol),
		"iot.link.establishing": .init(title: "Establishing connection", symbol: ConnectionState.connecting(.establishing).symbol),
		"iot.link.discovering": .init(title: "Discovering services", symbol: ConnectionState.connecting(.discovering).symbol),
		"iot.link.configuring": .init(title: "Configuring communication", symbol: ConnectionState.connecting(.configuring).symbol),
		"iot.link.unavailable": .init(title: "Communication unavailable", symbol: ConnectionState.disconnected().symbol),
		"iot.link.permissionDenied": .init(title: "Permission denied", symbol: ConnectionState.disconnected().symbol),
		"iot.link.deviceUnavailable": .init(title: "Device unavailable", symbol: ConnectionState.disconnected().symbol),
		"iot.link.timedOut": .init(title: "Connection timed out", symbol: ConnectionState.disconnected().symbol),
		"iot.link.connectionFailed": .init(title: "Connection failed", symbol: ConnectionState.disconnected().symbol),
		"iot.link.incompatibleDevice": .init(title: "Incompatible device", symbol: ConnectionState.disconnected().symbol),
		"iot.link.discoveryFailed": .init(title: "Device discovery failed", symbol: ConnectionState.disconnected().symbol),
		"iot.link.connectionLost": .init(title: "Connection lost", symbol: ConnectionState.disconnected().symbol),
		"iot.control": .init(
			title: "Requested value",
			summary: "The value the controller requests.",
			details: "Changing this value can send a command to the device.",
			aliases: ["control", "setpoint"]
		),
		"iot.feedback": .init(
			title: "Reported value",
			summary: "The value returned through feedback.",
			details: "Before feedback arrives, the property holds its default. A matching request and reading do not establish when the reading was taken.",
			aliases: ["feedback"]
		),
		"iot.rfid.detection": .init(title: "RFID detection", summary: "A tag read by a reader."),
		"iot.rfid.sample": .init(title: "RFID sample", summary: "A detection with its receipt time and repeat count."),
		"iot.rfid.reader": .init(title: "Reader ID", summary: "Identifies the reader that detected the tag."),
		"iot.rfid.tag": .init(title: "Tag ID", summary: "The original identifier bytes reported by the reader."),
		"iot.rfid.timestamp": .init(title: "Reader time", summary: "Milliseconds on the reader’s clock."),
		"iot.rfid.received": .init(title: "Received", summary: "When the host recorded the sample."),
		"iot.rfid.count": .init(title: "Read count", summary: "Consecutive detections of the same tag."),
		"iot.rfid.anotherRound": .init(title: "New round", summary: "The first detection of a tag or a repeat after the noise threshold.")
	]
}

extension RFIDDetection: SBJNomenclatureProviding {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotRfidDetection }
}

extension SampledRFIDDetection: SBJNomenclatureProviding {
	public static var nomenclature: SBJNomenclature { IoTNomenclature.iotRfidSample }
}
