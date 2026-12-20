# IoT Explorer

Open [IoTExplorer.xcodeproj](../IoTExplorer/IoTExplorer.xcodeproj) for the sample. Use the Swift package products below to embed individual features in an existing app. The package resolves SBJLocalization and SBJStructure. IoTFacilities links SBJGauge for controls; the app links SBJStructuredAI for the assistant. The base transport target has no UI, structure or model dependencies.

## What the sample discovers

[SampleCatalog](../IoTExplorer/Shared/SampleCatalog.swift) registers the Cube adapter, [Docking Station with display, Christof and Jove Express](VendorAdapters.md), and inspection rules for TJEx, Battery Service and Device Information. Register more services with `BLEFacilityRegistration.inspect(service)`. Discovery requires an advertised matching service. BLEClient retains one device and one selected service per peripheral. Registration order chooses the first matching service in an advertisement. The inspector covers that service. The Docking Station retains the deployed BLE namespace `Train Statio` and explicitly subscribes to RFID feedback. Its sample registration provides a description for the dock detector without subscribing to that characteristic. It does not enumerate every service on the radio.

The browser selects a complete facility entry ID. On macOS, iOS, tvOS and visionOS, discovery and connections are independent of selection. Opening a row connects it or returns to its retained session. Browsing back or selecting another device leaves existing connected devices operating, including polling, subscriptions and output requests. Disconnect explicitly releases only that device. Backgrounding or leaving the app requests shutdown of every retained device. On watchOS a single native NavigationStack destination owns the connection: discovery stops before connecting, Back and Disconnect release the device, and discovery and selection become available again after disconnection. The Watch does not retain readers outside their controls. A manual scan pause survives connection, disconnection and background/foreground transitions on all platforms. The Cube adapter retains its ordinary zero requests, stop exchange, automatic battery polling and toolbar name editor. Unknown devices receive no Cube commands. A registered service is a discovery hint. It grants no permission to write.

The circular-arrow Reset scanner button beside the scan toggle ends retained connections using their normal shutdown sequence, clears selection and discovery, and replaces the repository, BLE client and catalog. Scanning is requested again even if previously paused, subject to foreground and Watch navigation rules. After 15 seconds of incomplete session shutdown, the host tears down the old transport and warns about equipment outputs. Saved reported names, RFID assignments, last sightings, layout and assistant history remain. This restarts application discovery, not the peripheral hardware or the operating system’s Bluetooth service.

## Components to embed

| Owner | Component | Host responsibility |
| --- | --- | --- |
| IoTFacilities | DeviceBrowser | Supply the BLE client, repository and selection binding. Handle selection and connection lifetime. Optionally supply a scan-change closure when the host owns discovery intent across lifecycle changes, and a reset closure and resetting state when the host can rebuild the scanner. |
| IoTFacilities | DeviceIdentityView, OutputReportView, CubePortReportView | Compose a local read-only diagnostic report from device identity, status and intended port commands. |
| IoTFacilities | FacilityNameEditor | Present from a toolbar; edit reported labels separately from vendor API names. |
| IoTFacilities | FacilityIcon | Select default vendor artwork or the generic fallback. |
| IoTFacilities | ArduinoMatrixView, ArduinoDisplayView, ArduinoMatrixEditor, MatrixPanel | Present an immutable frame or live feedback; edit a separate local draft with drawing and movement tools. The host determines whether Apply is available. |
| IoTFacilities | CharacteristicInspector | Supply the selected BLEDevice. No extra subscription or automatic reads. |
| IoTFacilities | PowerControl and PowerPanel | Supply a SwiftUI binding or power channels. Choose how to stop the equipment. |
| IoTFacilities | DeviceReport | Choose the session identity and which decoded values may leave the inspector. |
| IoT Explorer | SystemHost and SystemAssistantBar | Keep application operations and status independent of AI availability. The AI adapter supplies a fresh report and a reviewed stop operation. |

For a connected device the complete inspector is one view.

```swift
CharacteristicInspector(device: device)
```

The inspector shows the service, name sources, characteristic display names, UUIDs, permissions, notification state, cached bytes and errors. Vendor descriptions appear when registered, followed by the UUID; otherwise standard Bluetooth names or the UUID itself identify a characteristic. The same resolved title feeds the detached assistant report. The inspector is passive: it shows values obtained through the device’s existing reads and subscriptions without initiating traffic itself. A cached value can predate the latest failure. The inspector decodes standard battery percentages and text identifiers. Unknown formats stay hexadecimal. Duplicate UUIDs remain separate rows without per-instance reads or cache attribution. No manual reads, raw writes or changes to notification interest are offered.

The sample [power panel](../Sources/IoTFacilities/Presentation/PowerPanel.swift) can use a Cube session or a Power Functions facility. The host supplies the stop operation.

```swift
PowerPanel(outputs: facility.outputs, allOff: facility.fullStop)
```

Pass a disconnect action into PowerPanel to place it in the gauge rectangle’s upper-left corner; All Off is in the upper-right corner. Both use bordered, filled button surfaces with the entire square label available for activation. A secondary rounded border surrounds the complete gauge and corner actions, visually separating them from the controls. The standalone motor gauge shows requested power, idle band, vendor image, plug/connection, graduated battery and continuously varying bulb indicators. The plug pulses on an actual successful battery reading. Speed and idle share one compact control card beneath the gauge. Lighting uses only a scrubber. Read-only identity, output and characteristic information occupies the other pane. Only a separate feedback value produces a measured reading. Cube battery reads begin one second after connection and repeat after 30 seconds; the first battery reading is followed by a vendor-name query. Shutdown cancels polling. The name editor refreshes the vendor name on opening and normalizes Cube name drafts and verifies writes with bounded readback retries even when a write returns an error. Failed verification shows the write diagnostic and last observed name. The Cube defers automatic telemetry and independent name queries during the rename exchange; overlapping API writes are rejected before calling the vendor. The separate pencil button precedes a leading-aligned display-name label in the toolbar; Watch uses its native title and separate edit action. The right pane exposes Hardware, Advertised, API and Reported names independently. The application label is persisted by peripheral UUID. The native two-column NavigationSplitView keeps discovery and controls separate on macOS, iOS, tvOS and visionOS. Watch uses a NavigationStack with a single device destination. The list-in-a-rectangle Device Report button toggles a trailing inspector, initially hidden, which adapts to a sheet in compact presentations (a report sheet is used on watchOS and tvOS). The assistant bar occupies its own layout space below navigation, not an overlay. Explorer disables conversation search through the assistant view options. On macOS the native vertical split divider resizes the assistant; supported touch platforms supply a resize handle. The native navigation pane retains its toolbar safe area; the assistant pane clips to its own bounds. The split view is sized to the window’s proposed content area. The AI transcript and review scroll within the proposed lower-pane height while the composer retains its intrinsic height with compact vertical padding. The transcript can shrink to 24 points without removing the composer. Layout preferences remember discovery visibility and width, regular-size report visibility and transcript height, while the framework restores the inspector width and window state where supported. Compact report sheets are not reopened automatically on launch. SystemHost owns application status and operations. When AI is ready, host status enters the transcript through SBJAssistant.appendStatus(_:); otherwise the assistant surface is the same fixed-height status line. Status text is not sent as a user prompt or inference history. RFID assignment and sightings appear in the detail/report pane, not the controls pane.

The Arduino station control pane embeds the full matrix editor directly in its existing scroll view. Until edited, the working frame follows reported feedback; after editing, incoming feedback does not overwrite the draft. The report pane displays read-only feedback, not the draft. Loading feedback returns the editor to the reported frame. Loading, drawing, shifting and exporting never send a command; Apply explicitly writes the working frame.

## A report is a point-in-time value

[DeviceReport](../Sources/IoTFacilities/Structure/DeviceReport.swift) separates session identity and request revisions from the model-visible DeviceStatus. The structural graph contains CharacteristicStatus and OutputStatus values. There are no peripheral references, writable hardware bindings or subscriptions in the document. Editing a copy cannot issue any commands. The default disclosure policy omits decoded values and all raw payloads. Explorer opts in to recognized text and battery readings except serial numbers. Device names remain visible.

## One application factory

Create one repository and one RFIDLocations registry per tag namespace. The sample keeps [registration](../IoTExplorer/Shared/SampleCatalog.swift) separate from navigation. A minimal catalog can use the following declarations inside a main-actor factory with validated wiring.

```swift
let repository = FacilityRepository()
let locations = RFIDLocations()
let client = repository.addBLE([
	.circuitCube(wiring: wiring, locations: locations),
	.rfidStation(
		BLEServiceIdentity(
			baseAddress: DeviceAddress(), identifier: Data("Train Statio".utf8),
			name: "Docking Station"
		),
		address: DeviceAddress(component: EmptyComponent(1), channel: PropertyChannel.feedback),
		locations: locations
	)
])
let system = FacilitySystem(repository: repository, locations: locations,
	radio: { client.radioState.presentedValue })
```

Retain the system and client. Start scanning with repository.setScanning(true). The optional forwardTo parameter takes an RFIDConsumer such as a PF scanner. PFClient accepts events only while scanning. Each station subscribes for its connection lifetime. An application-defined facility can supply FacilityStatusProviding.deviceStatus without granting any commands.

## RFID identity and location

Assign a tag in the station detail panel after discovering the Cube once. Another app can call locations.assign(tag:to:name:) with a known peripheral UUID. Tags must be nonzero and unique in that namespace. On platforms other than Watch, return to discovery or select another device to leave the reader connected. Return to the reader to disconnect. On Watch, leaving the reader destination disconnects it and resumes requested scanning. A sighting can identify the assigned Cube with its radio off. A last known location is historical evidence. A silent reader cannot establish whether the Cube moved.

Explorer stores assigned tag bytes, peripheral IDs, names and last sightings locally in UserDefaults on assignment, removal and normal background or view exit. Forget a tag in its Cube or station detail panel. Force quitting before the next save may lose a recent sighting. The app does not synchronize assignments between devices. Raw tag bytes and characteristic payloads are excluded from the assistant report.

## Embed an assistant

The sample separates the observable [SystemHost](../IoTExplorer/Shared/SystemHost.swift) from the [assistant surface](../IoTExplorer/Shared/ExplorerAssistant.swift). The host retains and observes each independent connection, selection and status on every platform. Watch restricts the retained set to one connection and defers discovery until it is released. Its status receiver is optional. The [AI adapter](../IoTExplorer/IoTExplorer/Assistant/SystemAssistantBar.swift) is compiled only on supported platforms and connects the retained assistant transcript to the host. The root app always embeds the same surface.

```swift
SystemAssistantBar(host: host)
```

The AI adapter turns the current SystemReport into a revision-bound host document and submits only explicitly reviewed system stop requests. SystemStatus contains requested scanning, radio status, device reports, current reader samples, last sightings and visible stop targets. DeviceStatus carries selection as data. The command applies to all eligible registered Cube and PF outputs, regardless of selection. Advice, status messages, unknown devices, unassigned tags and structural edits confer no command authority. Build with the SBJStructuredAI version that provides the status-message API.

## Lessons from the earlier apps

Jove’s Landing kept connection, battery and control state visible together. Its scrubbers, watch adjustments and distinct stop action translate to reusable controls. SBJLego distinguished requested power from calibration and sensed values. The report keeps these separate even when a device reports nothing. Building assignments, train identities, station behavior, camera navigation and artwork remain application decisions. No dependency on either original project is required.
