# Facilities and the application factory

A scanner discovers a device. The application knows what that device operates. A controller with two panels can supply two independently selectable facilities while sharing one physical connection. Two otherwise identical controllers can also need different wiring. Keep those decisions in one application factory.

Select the `IoTFacilities` and `IoTByJove` products. Add `IoTVendors` only if the application uses a vendor adapter. A screen operating a single known peripheral can continue to work directly with its scanner.

## Start with a repository

Use an existing facility where it fits. For inspection of a standard service without any vendor command policy:

```swift
import IoTByJove
import IoTFacilities

@MainActor
func makeRepository() -> FacilityRepository {
	let repository = FacilityRepository()
	repository.addBLE([
		.inspect(BLEServiceIdentity(standard: .battery))
	])
	return repository
}
```

Retain the repository on the main actor, call `setScanning(true)`, observe `facilities`, and select by `FacilityEntry.ID`. Call `entry.connect()` on selection and `entry.disconnect()` to relinquish ownership after any required stop exchange. For custom equipment, see the typed composition sections below. A custom facility can conform directly to `Facility` (or `BLEFacility` for a device-backed model); it need not create a distinct scanner.

The [README](../../README.md#3-build-facilities) provides an overview of the concepts and concrete view selection. The [presentation guide](Presentation.md) explains how to attach standard or custom controls and reports.

## Registration rules

- `addBLE` and `addBonjour` derive their service list in declaration order. Duplicate service identities share one scan request. BLE compares canonical service IDs. An advertised name can change.
- Matching runs once when a device instance arrives. List specific rules before the general rule for a service. Use a stable ID or known metadata when two devices advertise the same service. The first match wins. Its factory can return zero, one or several facilities. The builder produces definitions, not connected devices. In the repository, access the original model through `entry.facility`; its selected presentation is stored separately.
- An empty result deliberately ignores this appearance. A fallback handles a discovered device for which every rule declined. The scanner can only report discoveries allowed by its service filters.
- `addScanner` accepts a typed device-to-facility builder for a custom scanner, a test double or a vendor scanner such as PFClient. Registering the same scanner instance twice returns false. A scanner added after scanning starts adopts the active setting.
- A factory is retained. Capture an owning repository weakly if a callback must refer back to it. Keep transmitter selection and RFID routing in the composition that knows which reader and transmitter belong together. An indirectly addressed facility can use `FacilityConnection(observing: { device.pfConnectionState })`.

For example, an application with two configured devices can build the following registration list. The factory arguments are application-supplied closures.

```swift
@MainActor
func registerDevices(
	in repository: FacilityRepository,
	service: BLEServiceIdentity,
	primaryID: UUID,
	primary: @escaping @MainActor (BLEDevice) -> [FacilityDefinition],
	secondary: @escaping @MainActor (BLEDevice) -> [FacilityDefinition]
) {
	repository.addBLE([
		.init(service, matching: { $0.id == primaryID }, make: primary),
		.init(service, make: secondary)
	])
}
```

## Identity and observation

An entry ID combines a scanner registration UUID, a source device UUID and a logical facility UUID. It is scoped to that registration. Supply distinct stable facility IDs for separate roles on one device. The first duplicate device or facility ID within its scope wins. Each output should be a separate facility instance.

The initial snapshot is processed synchronously. Subsequent observable device-list changes reconcile on the main actor. Changes can coalesce. Call `refresh()` for a scanner without Observation support. The repository retains the existing facilities when devices reorder or names change. Reading the sorted list observes the names, so an observable rename can move a row without resetting control or feedback.

A replacement class instance with the same device UUID gets fresh facilities. Value devices use the UUID alone. Re-resolve the selected ID in the current collection after replacement. An old entry cannot operate the replacement. A new Bonjour discovery may have a new device UUID.

## Connection ownership and shutdown

Share the **same** FacilityConnection instance between every entry using a physical session. For two panels, construct the connection once inside the factory and pass it to both initializers. The first active entry requests connection. Additional entries share the session. Only the last release requests disconnection. Set `autoConnects` to false for selection-driven operation. The default is true to preserve discovery-driven operation.

`isActive` records ownership. `connectionState` reads the transport's actual state, including progress and failure. An inactive entry can still see an active shared connection. After a failure, explicitly call connect to retry. There is no timer or retry loop.

Stopping scanning preserves each scanner's existing discovery behavior. BLE retains known devices, Bonjour can clear them and PF can still expire detections. Removal calls `didRemove()` once for application cleanup before releasing active ownership. Use `removeScanner(_:)` or `shutdown()` for deterministic teardown. Shutdown unregisters the scanners.

A facility that implements `StoppableFacility` can receive `entry.fullStop()`. Its Boolean result reports dispatch only. For hardware requiring an acknowledged stop, complete the vendor-specific exchange before releasing the session. Removal, disconnect and deinitialization cannot establish a physical stop. A facility can supply an awaited stop through prepareDisconnect(); the host decides when to await it and release the connection. CircuitCubeFacility implements this using its existing session shutdown sequence.

[Transport interfaces](../IoTByJove/PublicInterfaces.md) · [Assistant integration](../IoTAI/AI.md) · [Tests](Testing.md)

Device-backed facilities forward their device’s observable DeviceNames instance; composed facilities can supply an independent application identity. The default Facility.name accessor returns names.displayName. A logical role can override that requirement to distinguish itself without changing the underlying shared device names; repository sorting and system reports use the facility name. Vendor adapters attach optional read/write operations directly to the shared identity, while application labels are assigned through names.reported. The facility provides its default icon as an overridable FacilityIcon resource value. Inspection registrations can supply an icon explicitly; the reusable layer does not infer application or vendor identity from sample names or UUIDs.

## Typed composition

A logical facility exposes a typed group of capabilities. The physical connection owns hardware lifetime. Use ordinary Swift structures for the component members and SBJStructure when their definitions need structural discovery. There is no requirement to use a composition macro or property wrappers.

### One peripheral, many components

Use one BLEComponentSession per physical peripheral. Its factory receives a BLEComponentScope. Reusable component factories on the scope create and retire a matrix, RFID reader, register or Power Functions route with the current connection generation. For example:

```swift
struct StationComponents {
	let matrix: ArduinoDisplay
	let reader: BLERFIDProducer
}

let session = BLEComponentSession(device: device) { scope in
	StationComponents(
		matrix: scope.matrix(),
		reader: scope.rfid(at: readerAddress)
	)
}
```

The session creates members before the physical connection, once per generation. The scope's `own(_:invalidate:)` associates custom components with explicit teardown; `onRelease` registers additional cleanup. Final release or retry retires the scope before running cleanup once in reverse registration order. An adapter needing whole-group teardown can instead supply its existing make and invalidate closures. Do not invent automatic stop commands from the shape of a model. Circuit Cube retains its vendor-specific session and stop exchange.

Use `session.facility()` to expose the full model. To expose separate logical facilities, supply distinct stable IDs and project typed members of the model:

```swift
session.facility(
	id: matrixID,
	title: "Matrix",
	components: \.matrix
)

session.facility(
	id: readerID,
	title: "RFID",
	components: \.reader
)
```

Each is a ComponentFacility with its own identity but a shared physical lease. The same technique supports projected structures with several members. A projection does not manufacture copies of live hardware; retain the original members. Live components are optional outside their connection generation. Releasing one panel does not retire the session while another panel holds it.

Use [facility presentation](Presentation.md) to select a separate view for each group.

### Several peripherals, one logical facility

Resolve already registered scanner facilities against installation identities. The convenient single-facility form of addComposition supplies the combined connection and constructs the typed facility:

```swift
struct StationComponents {
	let panel: InspectionFacility
	let reader: RFIDStation
}

repository.addComposition(
	id: stationID,
	names: DeviceNames(reported: "Station"),
	resolve: { resolver -> StationComponents? in
		guard let panel = resolver.require(InspectionFacility.self, device: panelID),
			let reader = resolver.require(RFIDStation.self, device: readerID) else { return nil }
		return StationComponents(panel: panel, reader: reader)
	}
) { facility in
	facility.presented { model, _ in
		Text(model.components.reader.name)
	}
}
```

The resolver is a side-effect-free function of the current snapshot. Missing or ambiguous matches prevent construction. The repository retains the typed group while the same required instances remain present; removal or replacement invalidates dependent entries before underlying components are removed. Reappearance creates new entries with independent ownership tokens. The selectors use configured physical IDs, optionally narrowed by logical facility ID.

The more general composition builder receives the resolved components and combined connection to construct multiple logical roles. The combined connection acquires each distinct required link once, preserves shared links while other owners remain, and reports connected only when all required links are connected. Its displayed failure is the first required link with a reported failure. Retry is explicit.

Pass `presentFacilities: false` to register scanner facilities that should exist only as components. Those entries are not selected or automatically connected independently; a composition acquires their links. A composition can depend on scanner facilities, not other compositions. A resolved group's members are stable references; their individual operational state still changes with the links.

### Operational contracts

ComponentFacility is the same logical type for single-device and multi-device groups. It exposes the declared component type to SBJStructure. A single-peripheral group also supplies its physical BLE identity for inspection; a multi-device group does not impersonate a single peripheral. Report closures must observe cached state without issuing I/O.

A composition does not implicitly acquire command permission or synthesize a hardware operation. The existing system-wide stop coordinator includes eligible physical power components leased by an active composition even when those physical entries are hidden. An installation combining hardware that requires an awaited stop must explicitly coordinate that stop before releasing its links; the generic composition builder does not synthesize vendor shutdown exchanges. Host publication and remote discovery are not part of this API.

Live resource owners opt out of document-like content and equivalence when that classification is misleading; component values and observations retain meaningful content semantics. See [structural modeling](../StructuralModeling.md). The normal control and explicit operation methods remain the supported hardware request paths. Structural descriptors and discovered characteristic capabilities do not authorize commands. Retaining a scoped matrix, register, RFID reader or PF route after final release does not authorize use in a replacement generation.

Facilities supplying cached operational observations implement FacilityOperationalReporting. System reports read those observations, request revisions and stop eligibility through the reporting contract. A facility can also supply detached descriptive status through FacilityStatusProviding. The [assistant integration](../IoTAI/AI.md) uses the actual installation rather than the diagnostic report as its information source.

## Typed installation groups

Represent installed categories of equipment with `BLEFacilityGroup<Model>` or `BonjourFacilityGroup<Model>`, which retain a concrete model type alongside the existing transport registration rules. Supply the same repository to each group and register the combined rules with one scanner. A group's `facilities` is a typed view of currently presented repository entries, not a copied model or an additional connection owner. Grouping is by concrete model type; several different rules may contribute models of the same type. Shared physical ownership and split logical roles continue to use the repository and component sessions.

Collection paths use SBJStructure’s declared-name convention. A structured facility can expose its existing name as a computed property; unnamed models use the shared positional fallback. Actor-isolated names do not require explicit element-name key paths.

Declare the groups on the actual installation configuration. A structured configuration retains the compile-time vocabulary even when there are no discovered instances; no registration factory needs to run to describe that vocabulary. See the [Explorer configuration](../../IoTExplorer/Composition/ExplorerConfiguration.swift) for a concrete composition.

## Optional application host

`BLEFacilityHost` is a reusable coordinator for a BLE-driven application, not a discoverable facility or a required framework root. Supply the repository, scanner, system report and persistence callback through `BLEFacilityConfiguration`, plus an installation rebuild closure. Choose navigation-owned connections (for example a small watch display) or retained connections. The host preserves manual scan intent, observes the selected and retained sessions, awaits vendor-specific requested stops, and handles scanner reset. Its bounded event log is available whether or not an assistant is attached. For non-BLE or specialized installations, the repository and entry lifecycle remain available independently.

## Docking feedback

A docking component is read-only. The installation chooses the sensor address and maps the received byte to a `DockingState`; unknown codes and missing observations are distinct from a reported undocked state. A scoped factory retires the underlying register when the last lease is released. Use `BLEFacilityRegistration.docking(_:address:decode:)` for a standalone docking facility, or a typed session and `scope.docking(at:decode:)` to embed it in a larger station. Select its view independently of the sensor encoding. No implicit charging command is provided.

Device-managed setup may use `scope.onConnection { state in ... }` to synchronize configuration after readiness and to cancel on loss. The scope owns the subscription and releases it with the component generation. Explorer uses this for the [station RFID registry](../Arduino/Station.md).


## Installation registrations

An application may inject a `FacilityRegistry` into its repository, independently
of resolved composition and component leases. The registry owns logical identity,
metadata, optional RFID and explicit association; it neither constructs facilities
nor changes transport routing. See [registration](Registration.md).
