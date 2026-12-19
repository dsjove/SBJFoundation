# IoTByJove

Discover nearby devices, connect to BLE peripherals and observe what the hardware reports after a command. For example, a controller can show both the level a user requested and the level a device last reported.

| Product | Choose it for |
| --- | --- |
| `IoTByJove` | BLE, Bonjour discovery, HTTP request throttling, RFID sampling, binary codecs and device properties |
| `IoTVendors` | Circuit Cube, Power Functions, [Jove BLE, Arduino R4 and ESP camera](Documentation/VendorAdapters.md) |
| `IoTFacilities` | Facility registration, configured equipment, power and feedback, structural reports, discovery UI and characteristic inspection |

Select the lowest layer that covers your application. The [SBJFoundation umbrella](../../Package.swift) selects the base product. The [manifest](Package.swift) resolves SBJLocalization and SBJStructure. The transport and vendor targets have no dependency on SBJStructure. IoTFacilities adds SBJGauge for reusable controls. Only IoT Explorer adds SBJStructuredAI.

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

Services support [composed addresses and explicit Bluetooth UUIDs](Documentation/PublicInterfaces.md#ble-identifiers). Retain the client for the lifetime of its devices. BLEClient owns the radio and BLEDevice manages one peripheral. See [migration from raw peripherals](Documentation/PublicInterfaces.md#ble-peripheral-ownership). Observe `devices`, stop scanning when the browser closes and connect only to the selected peripheral. The [IoT Explorer](IoTExplorer/Shared/ContentView.swift) shows discovery and connection.

## Playgrounds

Select the `IoTByJovePlaygrounds` scheme with a Mac destination and open the canvas in the linked file. The [control and feedback preview](Playgrounds/ControlledPropertyPlayground.swift) runs without hardware. Move the slider, then return the encoded value as feedback to see the effect of integer scaling.

## IoT Explorer

See [using the components](Documentation/Explorer.md). The sample uses one facility repository for Circuit Cube, four custom services, Battery Service and Device Information. Change CubeSetup.selected in [SampleCatalog.swift](IoTExplorer/Shared/SampleCatalog.swift) to choose the train, two independent motors, a coordinated drive or two lighting groups. Review [power capabilities](Documentation/PowerCapabilities.md) before connecting hardware.

On macOS, iOS, tvOS and visionOS the scanner opens selected devices in a native adaptive split view. Discovery and multiple retained device connections operate independently of selection. On Watch, a single NavigationStack destination owns one connection and scanning is limited to the discovery list. The optional report is an inspector or a compact report sheet. The assistant has its own space beneath controls, with persistent layout preferences. The gauges show requested settings. The report presents known characteristic names alongside their underlying identifiers and raw data. On supported Apple Intelligence destinations the message bar reads the entire system, including unselected facilities and last RFID sightings. All Off requires review of every eligible target. See [review and evidence](Documentation/PowerCapabilities.md).

The app uses [SBJLocalization presentation metadata](Documentation/PublicInterfaces.md) for connection status, actions, port labels and accessibility. Both app targets link SBJLocalization directly.

Open `IoTExplorer/IoTExplorer.xcodeproj` with Xcode supporting Swift 6.4. Keep `SBJLocalization`, `SBJGauge`, `SBJStructure`, `SBJStructuredAI` and their dependencies in the Foundation Packages directory. The [assistant](IoTExplorer/IoTExplorer/Assistant/SystemAssistantBar.swift) is source in the main application target. Choose `IoTExplorer` for Mac, iPhone, iPad, Apple TV or Vision Pro. For Apple Watch, run `IoTExplorerWatch Watch App`. The app project targets OS version 27.2 on each platform. Check signing before deploying to hardware.

| Destination | Controls |
| --- | --- |
| Mac, iPhone, iPad, Vision Pro | Power gauges and continuous scrub controls |
| Apple Watch | Digital Crown and five-point buttons |
| Apple TV | Remote-adjustable scrub controls and five-point buttons |

Use Reset scanner in the device list to close connections, discard discovery state and start fresh without relaunching the app. The sample shows Bluetooth availability while browsing. Use `BLEClient.radioState` to distinguish a requested scan from an active scan and `BLEDevice.valueFailure(for:)` to inspect a failed update.

Power commands retain the tested timing by default. The [hardware test plan](Documentation/Testing.md) describes the optional R3 write-only mode.

The scan list and heading use the resolved facility display name. The API editor uses only the vendor name. The toolbar opens separate API and Reported name editors; the diagnostic pane shows Hardware, Advertised, API and Reported names independently. The application label takes display precedence and Explorer persists it locally. The editor reads the current module name when opened; use Read to refresh it. Edit the draft and choose Apply to write and verify it. Apply affects only the vendor API name; the application’s Reported label remains independent. The Cube queries its actual API name after reconnecting.

On Apple Watch, tap the motor gauge or Adjust brightness and turn the Digital Crown in one-point steps. Changes take effect as you turn. Tap Done to return or All Off to request zero on both controls. The Crown scrolls the main screen.

Run on physical hardware and allow Bluetooth. Each device connects directly. On Watch only one may be connected at a time. On other platforms multiple connections can remain active while browsing; initially test one at a time with the motor unloaded. Connect, confirm the automatic battery reading, and try the lights first. Each scrub control or step button sends changes immediately. In the default train profile, motor (A) and lights (B and C) update independently. Motor settings below 25% magnitude request zero. Check both motor directions. Use All Off and verify the outputs before disconnecting or leaving the app. Backgrounding requests a stop, but suspension or a lost connection can prevent delivery.

The reusable [browser, inspector, power controls, vendor icons and name editor](Sources/IoTFacilities/Presentation) live in IoTFacilities. The sample composes controls on the left and a diagnostic report on the right, stacking them on compact screens. The host owns selection and connection lifetime.

## When to use it

Use the reusable transport and vendor boundaries when supporting multiple peripherals or communication protocols. A direct adapter may be simpler for a single known device. Sending a command does not establish that hardware applied it; requested and observed values remain distinct.

## Integration

See the product selection above and [Package.swift](Package.swift) for platform minimums and dependencies.

## System walkthrough

Discover a Cube and a Train Station. Open the station, present the tag and assign it to the Cube. On non-Watch platforms, choose Keep listening and browse to continue scanning with the station connected. On Watch, returning to discovery disconnects the station. A tagged Cube can now be identified at the reader while powered off. Use the motor idle scrubber at any requested power. Lowering idle can energize a motor immediately; test with the motor unloaded. Changes last for the current connection.

## Documentation

- [Implementation review](Documentation/ImplementationReview.md) — Findings, corrections and remaining hardware checks.
- [Explorer](Documentation/Explorer.md) — System reporting, assistant integration and tag assignment.

For standard paired control and feedback channels, use [@DeviceProperty](Documentation/DeviceProperty.md) with just `import IoTByJove`.

- [DomainProblem.md](Documentation/DomainProblem.md) — Organizational costs, duplicated knowledge, technical debt, package justification and tradeoffs in the shared domain.
- [Architecture.md](Documentation/Architecture.md) — Component responsibilities, ownership, dependencies and interactions.
- [PublicInterfaces.md](Documentation/PublicInterfaces.md) — Supported public API, usage and integration patterns.
- [APIReference.md](Documentation/APIReference.md) — Source-linked declaration reference and signatures.
- [Testing.md](Documentation/Testing.md) — Verification scope, regression coverage and limitations.
- [FutureArchitecture.md](Documentation/FutureArchitecture.md) — Proposed direction and boundaries; not implemented guarantees.
- [Explorer.md](Documentation/Explorer.md) — Reusable controls, device inspection, structural reports and assistant integration.
- [Facilities.md](Documentation/Facilities.md) — Factory, service matching, connection ownership and removal.
- [DeviceProperty.md](Documentation/DeviceProperty.md) — Static device address declaration and per-device property construction with the macro.

For contributors: [package agent instructions](AGENTS.md), [shared coding standards](../../Documentation/CodingStandards.md), [umbrella testing strategy](../../Documentation/Testing.md) and [package dependencies](../../Documentation/PackageDependencies.md).
