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

Use a trailing report view builder when a separate report is useful, or replace the standard view with an ordinary SwiftUI builder. Both builders receive the concrete facility and an explicit FacilityViewContext. They are evaluated only when rendered, not during discovery. A bare facility needs no presentation. View erasure is internal to the heterogeneous repository boundary; applications select views through the typed builders.

## Compose component views

With a live BLE component group, use `presentedComponents` to handle the availability of the current component generation automatically:

```swift
session.facility(icon: .arduino)
	.presentedComponents { components, context in
		ArduinoMatrixControls(display: components.matrix, context: context)
	} report: { components, _ in
		RFIDReaderView(reader: components.reader)
		ArduinoDisplayView(display: components.matrix)
	}
```

The shared navigation shell owns its Disconnect action, before the report toggle. Do not duplicate it in component control builders. A standalone FacilityControlView presents its own disconnect action by default. The helpers do not require a layout convention. Each facility may choose a different subset, order or custom view; the session owns the original components. Live view state is keyed to the physical generation so a replacement connection does not inherit the previous editor draft. For a stable multi-device group, `presented` exposes the concrete component facility directly.

The context binds power through the normal request method and checks current host admission. Facility-aware PowerPanel, ArduinoMatrixControls and JoveControllerControls use the context for controls, calibration and explicit writes. When editing a component of a multi-peripheral facility, pass that component's physical device explicitly to ArduinoMatrixControls for characteristic capability checks. These checks are observations and cannot prove delivery. Direct low-level controls remain available to consumers who own their own admission policy.

## Reusable controls

Power panels distinguish requested settings, delivery and measured feedback. See [power capabilities](PowerCapabilities.md). RFIDReaderView displays the current sample without assigning tags or inferring what a tag means. The Arduino editor operates on a local draft; drawing, refreshing from reported feedback and exporting do not transmit. One export sheet selects a native-size monochrome BMP, ASCII art or source format and shares it using the system share interface; all reflect the local draft. Multiple transfer representations support receiver compatibility, not application-defined format selection. Export, Refresh and Apply share the same action row. Only Apply requests a hardware write. Characteristic inspection uses the existing inventory and cache with no automatic read or write. Reported labels and vendor API names remain independent operations.

Use the [presentation sources](../../Sources/IoTFacilities/Presentation) directly or refer to [Explorer](../IoTExplorer/Explorer.md) for application integration.

## Build the application shell

Compose the individual `FacilityBrowser`, `FacilityControlView` and `FacilityReportView`, or use the optional `BLEFacilityNavigationView` with an application-configured host. Layout preference bindings and name persistence are supplied explicitly. The host can present `FacilityEventLogView` as a scrollable chronological event history or pass events to an optional assistant. Use `RFIDTagAssignmentView` with a registry, candidate predicate and persistence callback, and `RFIDLocationView` for one physical identity's historical location. `DockingStatusView` presents interpreted feedback without a write control.
