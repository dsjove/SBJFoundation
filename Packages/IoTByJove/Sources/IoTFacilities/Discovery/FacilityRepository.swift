import Foundation
import IoTByJove
import Observation

/// Owns scanners and reconciles their snapshots on the main actor.
@MainActor
@Observable
public final class FacilityRepository {
	public let registry: FacilityRegistry?
	@ObservationIgnored private var registryObservation: DeviceSubscription?
	private var sources: [any FacilitySource] = []
	private var compositions: [any CompositionSource] = []
	@ObservationIgnored private var reconciling = false
	@ObservationIgnored private var needsReconciliation = false
	public private(set) var scanning = false
	public var scanners: [any DeviceScanning] { sources.map { $0.scanner } }

	/// Presentation fallback for passive and offline registrations without a label.
	public func displayName(for record: FacilityRegistryRecord) -> String {
		record.name ?? facilities.first {
			record.binding?.matches(facility: $0.id.facility, sourceDevice: $0.id.device) == true
		}?.name ?? record.identity.title
	}

	/// Sorting reads the current observable names, so a rename needs no new scan.
	public var facilities: [FacilityEntry] {
		sortedEntries(sources.filter(\.presentsFacilities).flatMap { $0.entries } + compositions.flatMap { $0.entries })
	}

	/// Keep physical routes available to the existing system stop coordinator
	/// even when their presentation has been replaced by a logical grouping.
	var operationalEntries: [FacilityEntry] {
		sortedEntries(sources.flatMap { $0.entries } + compositions.flatMap { $0.entries })
	}

	var activeCompositionDependencies: Set<UUID> {
		Set(compositions.flatMap { $0.activeDependencies }.map(\.incarnation))
	}

	private func sortedEntries(_ entries: [FacilityEntry]) -> [FacilityEntry] {
		entries.filter { !$0.isRemoved }.sorted { left, right in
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

	public init(registry: FacilityRegistry? = nil) {
		self.registry = registry
		registryObservation = registry?.observeChanges { [weak self] in
			guard let self else { return }
			for entry in self.operationalEntries { entry.refreshRegisteredName() }
		}
	}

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
		presentFacilities: Bool = true,
		@FacilityBuilder _ make: @escaping @MainActor (S.Device) -> [FacilityDefinition]
	) -> Bool {
		guard !sources.contains(where: { $0.scanner === scanner }) else { return false }
		let source = ScannerSource(
			scanner, presentsFacilities: presentFacilities, registry: registry, make: make,
			changed: { [weak self] in self?.reconcileCompositions() }
		)
		sources.append(source)
		if scanner.scanning != scanning { scanner.scanning = scanning }
		source.start()
		reconcileCompositions()
		return true
	}

	/// Declare an assembly over typed scanner facilities. Resolution must be
	/// side-effect free; construction runs only when the required instances change.
	/// The assembly identity is independent of every physical device identity.
	@discardableResult
	public func addComposition<Components>(
		id: UUID,
		resolve: @escaping @MainActor (FacilityResolver) -> Components?,
		@FacilityBuilder make: @escaping @MainActor (Components, FacilityConnection) -> [FacilityDefinition]
	) -> Bool {
		guard !compositions.contains(where: { $0.id == id }) else { return false }
		compositions.append(ResolvedComposition(id: id, registry: registry, resolve: resolve, make: make))
		reconcileCompositions()
		return true
	}

	/// The common case: a single logical facility backed by several required
	/// scanner facilities. Resolution and connection ownership stay in the repository.
	@discardableResult
	public func addComposition<Components>(
		id: UUID,
		names: DeviceNames,
		icon: FacilityIcon = .generic,
		resolve: @escaping @MainActor (FacilityResolver) -> Components?,
		configure: @escaping @MainActor (ComponentFacility<Components>) -> FacilityDefinition = { .init($0) }
	) -> Bool {
		addComposition(id: id, resolve: resolve) { components, connection in
			configure(ComponentFacility(
				id: id, names: names, components: components, connection: connection, icon: icon
			))
		}
	}

	public func removeComposition(_ id: UUID) {
		guard let index = compositions.firstIndex(where: { $0.id == id }) else { return }
		let composition = compositions.remove(at: index)
		composition.stop()
	}

	private func reconcileCompositions() {
		guard !reconciling else {
			needsReconciliation = true
			return
		}
		reconciling = true
		defer { reconciling = false }
		repeat {
			needsReconciliation = false
			let available = sources.flatMap { $0.entries }.filter { !$0.isRemoved }
			for composition in compositions { composition.refresh(available) }
		} while needsReconciliation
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
		reconcileCompositions()
	}

	public func removeScanner(_ scanner: any DeviceScanning) {
		guard let index = sources.firstIndex(where: { $0.scanner === scanner }) else { return }
		let source = sources.remove(at: index)
		source.stop()
		reconcileCompositions()
	}

	/// Pausing discovery and relinquishing all sessions are separate operations.
	public func shutdown() {
		scanning = false
		let assemblies = compositions
		compositions.removeAll()
		for assembly in assemblies { assembly.stop() }
		let previous = sources
		sources.removeAll()
		for source in previous { source.stop() }
	}

	isolated deinit {
		for composition in compositions { composition.stop() }
		for source in sources { source.stop() }
	}
}

@MainActor
private protocol FacilitySource: AnyObject, Sendable {
	func start()
	var scanner: any DeviceScanning { get }
	var presentsFacilities: Bool { get }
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
	private let registry: FacilityRegistry?
	private let make: @MainActor (S.Device) -> [FacilityDefinition]
	private let changed: @MainActor () -> Void
	let presentsFacilities: Bool
	@ObservationIgnored private var groups: [UUID: Group] = [:]
	@ObservationIgnored private var stopped = false
	@ObservationIgnored private var syncing = false
	@ObservationIgnored private var pending = false
	private(set) var entries: [FacilityEntry] = []
	var scanner: any DeviceScanning { client }

	init(
		_ client: S,
		presentsFacilities: Bool,
		registry: FacilityRegistry?,
		make: @escaping @MainActor (S.Device) -> [FacilityDefinition],
		changed: @escaping @MainActor () -> Void
	) {
		self.client = client
		self.presentsFacilities = presentsFacilities
		self.registry = registry
		self.make = make
		self.changed = changed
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
			let created = make(device).compactMap { definition -> FacilityEntry? in
				guard ids.insert(definition.facility.id).inserted else { return nil }
				return FacilityEntry(scanner: scope, device: device.id, definition: definition, registry: registry)
			}
			guard !stopped else {
				for entry in created { entry.remove() }
				return
			}
			groups[device.id] = Group(device: device, entries: created)
			changed = true
			for entry in created where presentsFacilities && entry.facility.autoConnects { entry.connect() }
		}
		if changed && !stopped {
			entries = unique.flatMap { groups[$0.id]?.entries ?? [] }
			self.changed()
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

@MainActor
private protocol CompositionSource: AnyObject, Sendable {
	var id: UUID { get }
	var activeDependencies: [FacilityEntry] { get }
	var entries: [FacilityEntry] { get }
	func refresh(_ available: [FacilityEntry])
	func stop()
}

@MainActor
@Observable
private final class ResolvedComposition<Components>: CompositionSource {
	let id: UUID
	private let scope = UUID()
	private let registry: FacilityRegistry?
	private let resolve: @MainActor (FacilityResolver) -> Components?
	private let make: @MainActor (Components, FacilityConnection) -> [FacilityDefinition]
	@ObservationIgnored private var dependencies: [FacilityEntry] = []
	@ObservationIgnored private var stopped = false
	private(set) var entries: [FacilityEntry] = []
	var activeDependencies: [FacilityEntry] {
		entries.contains(where: \.isActive) ? dependencies.filter(\.hasConnectionOwner) : []
	}

	init(
		id: UUID,
		registry: FacilityRegistry?,
		resolve: @escaping @MainActor (FacilityResolver) -> Components?,
		make: @escaping @MainActor (Components, FacilityConnection) -> [FacilityDefinition]
	) {
		self.id = id
		self.registry = registry
		self.resolve = resolve
		self.make = make
	}

	func refresh(_ available: [FacilityEntry]) {
		guard !stopped else { return }
		let resolver = FacilityResolver(available)
		guard let components = resolve(resolver), resolver.complete, !resolver.dependencies.isEmpty else {
			invalidate()
			return
		}
		let required = resolver.dependencies
		guard required.map(\.incarnation) != dependencies.map(\.incarnation) else { return }
		invalidate()
		guard !stopped, required.allSatisfy({ !$0.isRemoved }) else { return }

		let connection = FacilityConnection(combining: required.map { $0.facility.connection })
		var seen: Set<UUID> = []
		let created = make(components, connection).compactMap { definition -> FacilityEntry? in
			guard seen.insert(definition.facility.id).inserted else { return nil }
			return FacilityEntry(scanner: scope, device: id, definition: definition, registry: registry)
		}
		guard !stopped, required.allSatisfy({ !$0.isRemoved }) else {
			for entry in created { entry.remove() }
			return
		}
		dependencies = required
		entries = created
		for dependency in required {
			dependency.observeRemoval(scope) { [weak self] in self?.invalidate() }
		}
		for entry in created where entry.facility.autoConnects { entry.connect() }
	}

	private func invalidate() {
		let previous = entries
		entries = []
		let required = dependencies
		dependencies = []
		for dependency in required { dependency.forgetRemoval(scope) }
		for entry in previous { entry.remove() }
	}

	func stop() {
		stopped = true
		invalidate()
	}
}
