import IoTVendors
import Foundation
import Observation
import IoTByJove

/// One registry per tag namespace. A sighting establishes last location only.
@MainActor
@Observable
public final class RFIDLocations {
	public struct Sighting: Codable, Equatable, Sendable {
		public let station: UUID
		public let location: String
		public let sample: SampledRFIDDetection
	}

	public enum Conflict: Error { case emptyTag, duplicateTag, duplicateDevice }

	public private(set) var assignments: [UUID: Data] = [:]
	public private(set) var names: [UUID: String] = [:]
	public private(set) var latest: Sighting?
	private var history: [Data: Sighting] = [:]

	public init() {}

	public func assign(
		tag: Data,
		to device: UUID,
		name: String? = nil
	) throws {
		guard tag.contains(where: { $0 != 0 }) else { throw Conflict.emptyTag }
		if assignments[device] == tag { return }
		guard assignments[device] == nil else { throw Conflict.duplicateDevice }
		guard !assignments.values.contains(tag) else { throw Conflict.duplicateTag }
		assignments[device] = tag
		names[device] = name
		if let latest, latest.sample.rfid.id == tag { history[tag] = latest }
	}

	public func unassign(_ device: UUID) {
		names[device] = nil
		if let tag = assignments.removeValue(forKey: device) {
			history[tag] = nil
			if latest?.sample.rfid.id == tag { latest = nil }
		}
	}

	public func lastSeen(_ device: UUID) -> Sighting? {
		guard let tag = assignments[device] else { return nil }
		return history[tag]
	}

	public func record(
		_ sample: SampledRFIDDetection,
		station: UUID,
		location: String
	) {
		let tag = sample.rfid.id
		guard tag.contains(where: { $0 != 0 }) else { return }
		let sighting = Sighting(station: station, location: location, sample: sample)
		if sample.date >= (latest?.sample.date ?? .distantPast) { latest = sighting }
		guard assignments.values.contains(tag), sample.date >= (history[tag]?.sample.date ?? .distantPast) else { return }
		history[tag] = sighting
	}
}

/// Own the live subscription for exactly one reader connection.
@MainActor
@Observable
public final class RFIDStation: BLEFacility, RFIDConsumer {
	public let device: BLEDevice
	public let location: String
	public let locations: RFIDLocations
	public var id: UUID { device.id }
	public let icon: FacilityIcon
	public var autoConnects: Bool { false }
	public private(set) var reader: BLERFIDProducer?
	@ObservationIgnored private weak var downstream: (any RFIDConsumer)?
	public private(set) var display: ArduinoDisplay?
	private let hasDisplay: Bool
	private let address: DeviceAddress
	private var subscription: UUID?

	@ObservationIgnored
	public private(set) lazy var connection = FacilityConnection(
		state: { [device] in device.connectionState },
		connect: { [weak self] in self?.open() },
		disconnect: { [weak self] in self?.close() }
	)

	public init(
		device: BLEDevice,
		location: String,
		locations: RFIDLocations,
		address: DeviceAddress,
		hasDisplay: Bool = false,
		icon: FacilityIcon = .generic,
		forwardTo consumer: (any RFIDConsumer)? = nil
	) {
		downstream = consumer
		self.device = device
		self.location = location
		self.locations = locations
		self.address = address
		self.hasDisplay = hasDisplay
		self.icon = icon
	}

	private func open() {
		guard device.connectionState.isDisconnected else { return }
		clearReader()
		let producer = BLERFIDProducer(
			device: device, component: address.component, category: address.category,
			subCategory: address.subCategory, channel: address.channel
		)
		if hasDisplay { display = ArduinoDisplay(device: device) }
		reader = producer
		subscription = producer.subscribe(self)
		device.connect()
	}

	private func clearReader() {
		if let subscription { reader?.unsubscribe(subscription) }
		subscription = nil
		display?.frame.invalidate()
		display = nil
		reader = nil
	}

	private func close() {
		clearReader()
		device.disconnect()
	}

	public func consumeRFID(_ detection: SampledRFIDDetection) {
		guard reader != nil, device.connectionState == .connected else { return }
		locations.record(detection, station: id, location: location)
		downstream?.consumeRFID(detection)
	}
}
