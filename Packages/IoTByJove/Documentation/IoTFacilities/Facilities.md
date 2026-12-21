# Facilities and the application factory

A scanner discovers a device. The application knows what that device operates. A controller with two panels can supply two independently selectable facilities while sharing one physical connection. Two otherwise identical controllers can also need different wiring. Keep those decisions in one application factory.

Select the `IoTFacilities` and `IoTByJove` products. Add `IoTVendors` only if the application uses a vendor adapter. A screen operating a single known peripheral can continue to work directly with its scanner.

## A single entry point

This example assumes a custom peripheral whose connection is owned directly by BLEDevice. For a vendor with its own startup and shutdown sequence, supply that adapter's operations instead.

```swift
import Foundation
import IoTByJove
import IoTFacilities

@MainActor
final class DisplayPanel: BLEFacility {
	let id: UUID
	let device: BLEDevice
	let connection: FacilityConnection
	var name: String { device.name }
	var autoConnects: Bool { false }

	init(device: BLEDevice) {
		id = device.id
		self.device = device
		connection = FacilityConnection(
			state: { device.connectionState },
			connect: { device.connect() },
			disconnect: { device.disconnect() }
		)
	}
}

extension FacilityRepository {
	static func characterDisplays() -> FacilityRepository {
		FacilityRepository { repository in
			repository.addBLE([
				.init(BLEServiceIdentity(name: "Sheet")) { device in
					[DisplayPanel(device: device)]
				}
			])
		}
	}
}
```

Retain the result of `FacilityRepository.characterDisplays()` on the main actor. Call `setScanning(true)`, observe `facilities` and select by `FacilityEntry.ID`. Call `entry.connect()` on selection and `entry.disconnect()` to relinquish that entry. The app can use an identical construction pattern for `FacilityRepository.jovesLanding()`.

## Registration rules

- `addBLE` and `addBonjour` derive their service list in declaration order. Duplicate service identities share one scan request. BLE compares canonical service IDs. An advertised name can change.
- Matching runs once when a device instance arrives. List specific rules before the general rule for a service. Use a stable ID or known metadata when two devices advertise the same service. The first match wins. Its factory can return zero, one or several facilities.
- An empty result deliberately ignores this appearance. A fallback handles a discovered device for which every rule declined. The scanner can only report discoveries allowed by its service filters.
- `addScanner` accepts the original typed device-to-array closure for a custom scanner, a test double or a vendor scanner such as PFClient. Registering the same scanner instance twice returns false. A scanner added after scanning starts adopts the active setting.
- A factory is retained. Capture an owning repository weakly if a callback must refer back to it. Keep transmitter selection and RFID routing in the composition that knows which reader and transmitter belong together. An indirectly addressed facility can use `FacilityConnection(observing: { device.pfConnectionState })`.

For example, an application with two configured devices can build the following registration list. The factory arguments are application-supplied closures.

```swift
@MainActor
func registerDevices(
	in repository: FacilityRepository,
	service: BLEServiceIdentity,
	primaryID: UUID,
	primary: @escaping @MainActor (BLEDevice) -> [any Facility],
	secondary: @escaping @MainActor (BLEDevice) -> [any Facility]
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

A facility that implements `StoppableFacility` can receive `entry.fullStop()`. Its Boolean result reports dispatch only. For hardware requiring an acknowledged stop, complete the vendor-specific exchange before releasing the session. Removal, disconnect and deinitialization cannot establish a physical stop. The existing IoT Explorer retains its own stop sequence.

[Transport interfaces](../IoTByJove/PublicInterfaces.md) · [Assistant integration](../IoTAI/AI.md) · [Tests](Testing.md)

Every facility forwards its device’s observable DeviceNames instance; the default Facility.name accessor returns names.displayName. Vendor adapters attach optional read/write operations directly to the shared identity, while application labels are assigned through names.reported. The facility provides its default icon as an overridable FacilityIcon resource value. Inspection registrations can supply an icon explicitly; the reusable layer does not infer application or vendor identity from sample names or UUIDs.
