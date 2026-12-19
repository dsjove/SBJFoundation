import Foundation
import IoTByJove
import Observation

/// Owns scanners and reconciles their snapshots on the main actor.
@MainActor
@Observable
public final class FacilityRepository {
	private var sources: [any FacilitySource] = []
	public private(set) var scanning = false
	public var scanners: [any DeviceScanning] { sources.map { $0.scanner } }

	/// Sorting reads the current observable names, so a rename needs no new scan.
	public var facilities: [FacilityEntry] {
		sources.flatMap { $0.entries }.sorted { left, right in
			let order = left.name.localizedStandardCompare(right.name)
			if order != .orderedSame { return order == .orderedAscending }
			if left.id.facility != right.id.facility {
				return left.id.facility.uuidString < right.id.facility.uuidString
			}
			if left.id.device != right.id.device {
				return left.id.device.uuidString < right.id.device.uuidString
			}
			return left.id.scanner.uuidString < right.id.scanner.uuidString
		}
	}

	public init() {}

	/// Configuration runs once. The application can expose this as one named factory.
	public convenience init(_ configure: @MainActor (FacilityRepository) -> Void) {
		self.init()
		configure(self)
	}

	/// Register each scanner instance once. Class devices are reconciled by
	/// object identity as well as UUID. Value devices use their UUID.
	@discardableResult
	public func addScanner<S: DeviceScanner>(
		_ scanner: S,
		_ make: @escaping @MainActor (S.Device) -> [any Facility]
	) -> Bool {
		guard !sources.contains(where: { $0.scanner === scanner }) else { return false }
		let source = ScannerSource(scanner, make: make)
		sources.append(source)
		if scanner.scanning != scanning { scanner.scanning = scanning }
		source.start()
		return true
	}

	public func setScanning(_ enabled: Bool) {
		scanning = enabled
		for source in sources where source.scanner.scanning != enabled {
			source.scanner.scanning = enabled
		}
	}

	/// Explicit reconciliation for sources that do not publish Observation changes.
	public func refresh() {
		for source in sources { source.refresh() }
	}

	public func removeScanner(_ scanner: any DeviceScanning) {
		guard let index = sources.firstIndex(where: { $0.scanner === scanner }) else { return }
		let source = sources.remove(at: index)
		source.stop()
	}

	/// Pausing discovery and relinquishing all sessions are separate operations.
	public func shutdown() {
		scanning = false
		let previous = sources
		sources.removeAll()
		for source in previous { source.stop() }
	}

	isolated deinit {
		for source in sources { source.stop() }
	}
}

@MainActor
private protocol FacilitySource: AnyObject, Sendable {
	func start()
	var scanner: any DeviceScanning { get }
	var entries: [FacilityEntry] { get }
	func refresh()
	func stop()
}

@MainActor
@Observable
private final class ScannerSource<S: DeviceScanner>: FacilitySource {
	private struct Group {
		let device: S.Device
		let entries: [FacilityEntry]
	}

	private let scope = UUID()
	private let client: S
	private let make: @MainActor (S.Device) -> [any Facility]
	@ObservationIgnored private var groups: [UUID: Group] = [:]
	@ObservationIgnored private var stopped = false
	@ObservationIgnored private var syncing = false
	@ObservationIgnored private var pending = false
	private(set) var entries: [FacilityEntry] = []
	var scanner: any DeviceScanning { client }

	init(_ client: S, make: @escaping @MainActor (S.Device) -> [any Facility]) {
		self.client = client
		self.make = make
	}

	func start() {
		guard !stopped else { return }
		// Track only the device list. Changes to controls and feedback must never
		// run construction again. Re-arm before calling application code.
		let update = scannerObserver(self)
		withObservationTracking {
			_ = client.devices
		} onChange: {
			update()
		}
		refresh()
	}

	func refresh() {
		guard !stopped else { return }
		guard !syncing else {
			pending = true
			return
		}
		syncing = true
		defer { syncing = false }
		repeat {
			pending = false
			reconcile(client.devices)
		} while pending && !stopped
	}

	private func sameInstance(_ lhs: S.Device, _ rhs: S.Device) -> Bool {
		guard S.Device.self is AnyObject.Type else { return true }
		return (lhs as AnyObject) === (rhs as AnyObject)
	}

	private func reconcile(_ devices: [S.Device]) {
		var seen: Set<UUID> = []
		let unique = devices.filter { seen.insert($0.id).inserted }
		let current = Dictionary(uniqueKeysWithValues: unique.map { ($0.id, $0) })
		var changed = false
		for (id, group) in groups {
			guard !stopped else { return }
			if let device = current[id] {
				if sameInstance(device, group.device) {
					continue
				}
			}
			groups.removeValue(forKey: id)
			changed = true
			for entry in group.entries { entry.remove() }
		}

		for device in unique where groups[device.id] == nil {
			guard !stopped else { return }
			var ids: Set<UUID> = []
			let created = make(device).compactMap { value -> FacilityEntry? in
				guard ids.insert(value.id).inserted else { return nil }
				return FacilityEntry(scanner: scope, device: device.id, value: value)
			}
			guard !stopped else {
				for entry in created { entry.remove() }
				return
			}
			groups[device.id] = Group(device: device, entries: created)
			changed = true
			for entry in created where entry.value.autoConnects { entry.connect() }
		}
		if changed && !stopped {
			entries = unique.flatMap { groups[$0.id]?.entries ?? [] }
		}
	}

	func stop() {
		guard !stopped else { return }
		stopped = true
		let previous = groups
		groups.removeAll()
		entries = []
		for group in previous.values {
			for entry in group.entries { entry.remove() }
		}
		if client.scanning { client.scanning = false }
	}
}

/// Erase the scanner type before crossing the Observation isolation boundary.
private func scannerObserver(_ source: any FacilitySource) -> @Sendable () -> Void {
	{ [weak source] in
		Task { @MainActor [weak source] in source?.start() }
	}
}
