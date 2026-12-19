import SwiftUI
import CoreBluetooth
import IoTByJove
import SBJLocalization

@MainActor
public struct CharacteristicInspector: View {
	private let device: BLEDevice
	private let showsIdentity: Bool
	public init(device: BLEDevice, showsIdentity: Bool = true) {
		self.device = device
		self.showsIdentity = showsIdentity
	}

	public var body: some View {
		let readings = device.discoveredCharacteristics
		VStack(alignment: .leading, spacing: 6) {
			if showsIdentity { DeviceIdentityView(device: device) }
			Text("Characteristics (\(readings.count))").font(.headline)
			ForEach(readings) { item in
				Divider()
				CharacteristicRow(device: device, item: item)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

@MainActor
public struct DeviceIdentityView: View {
	private let device: BLEDevice
	private let names: DeviceNames?
	public init(device: BLEDevice, names: DeviceNames? = nil) {
		self.device = device
		self.names = names
	}

	public var body: some View {
		let resolved = names ?? device.names
		VStack(alignment: .leading, spacing: 3) {
			Text("Device information").font(.headline)
			Text("Display name: \(resolved.displayName)")
			Text("Hardware: \(resolved.hardware ?? "Unknown")")
			Text("Advertised: \(resolved.advertised ?? "Unknown")")
			Text("API: \(resolved.api ?? "Unknown")")
			Text("Reported: \(resolved.reported ?? "Not assigned")")
			if let peripheral = device.peripheralName, peripheral != resolved.hardware {
				Text("Latest BLE peripheral name: \(peripheral)")
			}
			Text("Peripheral UUID: \(device.id.uuidString)").font(.caption.monospaced())
			Text("Connection: \(device.connectionState.presentedValue)")
			Text("Service: \(device.service.name)")
			Text(device.service.identifier.uuidString).font(.caption.monospaced())
		}
		.font(.callout)
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

@MainActor
private struct CharacteristicRow: View {
	let device: BLEDevice
	let item: BLECharacteristicReading
	@State private var admission: BLEReadRequestResult?

	private var properties: String {
		let flags: [(BLECharacteristicCapabilities, String)] = [
			(.read, "Read"), (.write, "Write"), (.writeWithoutResponse, "Write without response"),
			(.notify, "Notify"), (.indicate, "Indicate"), (.broadcast, "Broadcast"),
			(.authenticatedSignedWrites, "Signed writes"), (.extendedProperties, "Extended"),
			(.notifyEncryptionRequired, "Encrypted notify"), (.indicateEncryptionRequired, "Encrypted indicate")
		]
		return flags.compactMap { item.capabilities.contains($0.0) ? $0.1 : nil }.joined(separator: " · ")
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 5) {
			Text(verbatim: item.label).font(.subheadline.bold())
			if item.label != item.uuid { Text(verbatim: item.uuid).font(.caption.monospaced()) }
			if let summary = item.nomenclature?.summary {
				Text(verbatim: summary).foregroundStyle(.secondary)
			}
			Text(properties).foregroundStyle(.secondary)
			if item.ambiguous {
				Text("Repeated UUID. Individual values unavailable.")
			} else {
				if item.capabilities.supportsUpdates { Text("Updates: \(String(describing: item.notifications))") }
				if let data = item.cached {
					if let value = item.decoded { Text(verbatim: value).font(.headline) }
					Text("Cached · \(data.count) bytes")
					Text(verbatim: data.sbjHexFormat()).font(.caption.monospaced())
				} else {
					Text("No cached value").foregroundStyle(.secondary)
				}
				if let failure = item.failure { Text("Read error: \(String(describing: failure))").foregroundStyle(.orange) }
				if item.canRead {
					Button("Read") { admission = device.request(value: item.identity) }
						.disabled(device.connectionState != .connected)
					if let admission { Text("Last request: \(String(describing: admission))") }
				}
			}
		}
		.font(.callout)
	}
}
