# IoTByJove

Discover nearby devices, connect to BLE peripherals and observe what the hardware reports after a command. For example, a controller can show both the level a user requested and the level a device last reported.

| Product | Choose it for |
| --- | --- |
| `IoTByJove` | BLE, Bonjour discovery, HTTP request throttling, RFID sampling, binary codecs and device properties |
| `IoTVendors` | Circuit Cube and Power Functions adapters built on the base module |
| `IoTByJovePlaygrounds` | Control and feedback example for the macOS Debug preview canvas |

The [SBJFoundation umbrella](../../Package.swift) selects the base product. Add `IoTVendors` from this package for vendor adapters. Select both products when importing both modules directly. The [manifest](Package.swift) uses Swift tools 6.4 and resolves [SBJLocalization](../SBJLocalization/README.md) as a sibling.

## Example

```swift
import IoTByJove
import IoTVendors

@MainActor
func discoverCubes() -> BLEClient {
	let client = BLEClient(services: [CircuitCube.Service])
	client.scanning = true
	return client
}
```

Services support [composed addresses and explicit Bluetooth UUIDs](Documentation/PublicInterfaces.md#ble-identifiers). Retain the client for the lifetime of its devices. BLEClient owns the radio and BLEDevice manages one peripheral. See [migration from raw peripherals](Documentation/PublicInterfaces.md#ble-peripheral-ownership). Observe `devices`, stop scanning when the browser closes and connect only to the selected peripheral. The [Circuit Cube app](CircuitCubeApp/Shared/ContentView.swift) shows discovery and connection.

## Playgrounds

Select the `IoTByJovePlaygrounds` scheme with a Mac destination and open the canvas in the linked file. The [control and feedback preview](Playgrounds/ControlledPropertyPlayground.swift) runs without hardware. Move the slider, then return the encoded value as feedback to see the effect of integer scaling.

## Circuit Cube app

The app uses [SBJLocalization presentation metadata](Documentation/PublicInterfaces.md) for connection status, actions, port labels and accessibility. Both app targets link SBJLocalization directly.

Open `CircuitCubeApp/CircuitCubeApp.xcodeproj` with Xcode supporting Swift 6.4. Keep `SBJLocalization` beside `IoTByJove`. Choose `CircuitCubeApp` for Mac, iPhone, iPad, Apple TV or Vision Pro. For Apple Watch, run `CircuitCubeWatch Watch App`. The app project targets OS version 27.2 on each platform. Check signing before deploying to hardware.

| Destination | Controls |
| --- | --- |
| Mac, iPhone, iPad, Vision Pro | Sliders |
| Apple Watch | Digital Crown and five-point buttons |
| Apple TV | Remote-focusable five-point buttons |

The sample shows Bluetooth availability while browsing. Use `BLEClient.radioState` to distinguish a requested scan from an active scan and `BLEDevice.valueFailure(for:)` to inspect a failed update.

Power commands retain the tested timing by default. The [hardware test plan](Documentation/Testing.md) describes the optional R3 write-only mode.

The scan list, heading and name editor use the same device name. The editor shows available advertising, CoreBluetooth and cube-reported names separately. Use Read Name to load the current module name. Edit the draft and choose Apply to write and verify it. Apply affects only the name.

On Apple Watch, tap the motor or lights percentage and turn the Digital Crown in one-point steps. Changes take effect as you turn. Tap Done to return or All Off to request zero on both controls. The Crown scrolls the main screen.

Run on physical hardware and allow Bluetooth. Each device connects directly. Test one at a time with the motor unloaded. Connect, read the battery voltage, and try the lights first. Each slider or step button sends changes immediately. Motor (A) and lights (B and C) update independently. Motor settings below 25% magnitude request zero. Check both motor directions. Use All Off and verify the outputs before disconnecting or leaving the app. Backgrounding requests a stop, but suspension or a lost connection can prevent delivery.

The shared `CircuitCubeApp/Presentation` views use SwiftUI bindings and callbacks. `DeviceBrowser` accepts identifiable devices, `PowerControl` edits a percentage and `CubeControls` combines the outputs and battery actions. The app owns discovery, connection, command encoding decisions and lifecycle.

## When to use it

Use the reusable transport and vendor boundaries when supporting multiple peripherals or communication protocols. A direct adapter may be simpler for a single known device. Sending a command does not establish that hardware applied it; requested and observed values remain distinct.

## Integration

See the product selection above and [Package.swift](Package.swift) for platform minimums and dependencies.

## Documentation

For standard paired control and feedback channels, use [@DeviceProperty](Documentation/DeviceProperty.md) with just `import IoTByJove`.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees.
- [DeviceProperty.md](Documentation/DeviceProperty.md) — Static device address declaration and per-device property construction with the macro.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
