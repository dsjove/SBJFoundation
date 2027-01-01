# Equipment presentation

The facility target supplies reusable SwiftUI controls and reports. The consumer owns connection and navigation lifetime; the facility browser observes its repository and selection. Select views while the concrete model remains in scope. There is no application-wide type switch or mandatory view registry.

## Select standard views

```swift
repository.addBLE([
	.init(CircuitCube.Service) { device in
		CircuitCubeFacility(device: device, wiring: wiring)
			.presented(controls: CircuitCubeControls.init)
	}
])
```

Replace the standard view with an ordinary SwiftUI builder. Device Information is a generic, read-only identity, output and characteristic inspector; facility-specific renderers and controls belong on the main page. Existing two-builder presentation calls remain source compatible and render their second builder after the controls on the main page. Builders receive the concrete facility and an explicit FacilityViewContext. They are evaluated only when rendered, not during discovery. A bare facility needs no presentation. View erasure is internal to the heterogeneous repository boundary; applications select views through the typed builders.

## Compose component views

With a live BLE component group, use `presentedComponents` to handle the availability of the current component generation automatically:

```swift
session.facility(icon: .arduino)
	.presentedComponents { components, context in
		RFIDReaderView(reader: components.reader)
		ArduinoMatrixControls(display: components.matrix, context: context)
	}
```

The shared navigation shell owns its Disconnect action, before the report toggle. Do not duplicate it in component control builders. A standalone FacilityControlView presents its own disconnect action by default. The helpers do not require a layout convention. Each facility may choose a different subset, order or custom view; the session owns the original components. Live view state is keyed to the physical generation so a replacement connection does not inherit the previous editor draft. For a stable multi-device group, `presented` exposes the concrete component facility directly.

The context binds power through the normal request method and checks current host admission. Facility-aware PowerPanel, ArduinoMatrixControls and JoveControllerControls use the context for controls, calibration and explicit writes. When editing a component of a multi-peripheral facility, pass that component's physical device explicitly to ArduinoMatrixControls for characteristic capability checks. These checks are observations and cannot prove delivery. Direct low-level controls remain available to consumers who own their own admission policy.

## Reusable controls

Power panels distinguish requested settings, delivery and measured feedback. See [power capabilities](PowerCapabilities.md). RFIDReaderView displays the current sample without assigning tags or inferring what a tag means. ArduinoRFIDTimeoutControls edits a firmware-owned timeout explicitly, displays the reported duration in minutes:seconds using the shared SBJStructure formatter, accepts seconds or minutes:seconds and uses the facility context for admission. Resolve it from the same Arduino reader component in the physical session; it does not own an app timer or a registry. The Arduino matrix editor operates on a local draft by default. Once the device reports the submitted frame, the draft clears and subsequent RFID-driven device feedback is visible automatically. A differing unsent sketch remains available until Refresh or Apply. Sketch paints locally; Draw uses the same editing operations but submits each changed frame through the coalesced direct-frame endpoint. Move translates the local draft, with the eight-direction pad sharing movement semantics. Draw is available only when the direct endpoint is writable; selecting a mode does not transmit anything by itself. Compact icon grids group frame editing and mirroring, eight-direction translation with a center wrap toggle, the Sketch/Draw/Move stack, and an adjacent Share/Refresh/Apply stack. Clear and Fill use rectangular system symbols. The center Wrap toggle uses the custom monochrome `matrix.wrap` symbol from the IoTFacilities asset catalog, depicting one circle split across opposite edges of the matrix. Sharing and refreshing do not transmit, and Apply requests an animated hardware write and is highlighted when a local draft differs from reported device feedback. One export sheet selects a native-size monochrome BMP, ASCII art or source format and shares it using the system share interface; all reflect the local draft. Multiple transfer representations support receiver compatibility, not application-defined format selection. Characteristic inspection uses the existing inventory and cache with no automatic read or write. Reported labels and vendor API names remain independent operations.

Use the [presentation sources](../../Sources/IoTFacilities/Presentation) directly or refer to [Explorer](../IoTExplorer/Explorer.md) for application integration.

## Build the application shell

Compose the individual `FacilityBrowser`, `FacilityControlView` and `FacilityReportView`, or use the optional `BLEFacilityNavigationView` with an application-configured host. Layout preference bindings and name persistence are supplied explicitly. The host can present `FacilityEventLogView` as a scrollable chronological event history or pass events to an optional assistant. Use `FacilityRegistryView` for installation-wide registration management independent of discovery; it uses the same local matrix editor without a hardware route. The optional registry icon in `FacilityBrowser` and `FacilityControlView` prefers PNG, then matrix, then the facility default. The registry editor shows saved configuration only. The browser projects current RFID feedback from connected facilities; no history is maintained. `DockingStatusView` presents interpreted feedback without a write control.
