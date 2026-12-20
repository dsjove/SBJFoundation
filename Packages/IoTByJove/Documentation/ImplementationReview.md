# IoTByJove implementation review

## Recommendation

Keep the three public library products. Use the existing transport and vendor contracts for the next hardware acceptance pass. Verify the new reader subscription and system command path on real devices before extending automation. The sample can exercise several discoveries, a reader and a controlled Cube together. It still opens only one primary detail at a time.

## Findings and dispositions

| Priority | Finding | Change or residual risk |
| --- | --- | --- |
| High | The assistant disappeared on disconnect and could only describe a selected session. Selection alone could not identify the intended scope of a system command. | The root owns one foreground assistant. FacilitySystem captures every entry and a separate eligible target list. A reviewed All Off checks the system ID, document revision, entry identity, connection, request revisions and target list again before submission. A selected row does not narrow a system stop. |
| High | A radio or bridge can disappear between sequential writes. An accepted request cannot prove that an output stopped. | Preserve separate delivery and measurement fields. Declare the physical result indeterminate after dispatch. Never retry automatically. Multi-device dispatch cannot be atomic. The physical stop and background timing require hardware verification. |
| High | The former Cube motor reapplied its existing request whenever its idle threshold changed. Lowering the threshold could abruptly energize the motor. Explorer previously hid that adjustment. | Cube calibration can reapply a nonzero request and invalidates pending review. At a zero request, a separate command counter preserves an outstanding zero completion. Lowering the threshold can immediately energize a motor; zero requested is not evidence of a stationary motor. PF calibration remains read-only. |
| High | A tag can be visible while its Cube is off. Treating sightings as connections or matching by padded UUID risks routing a command to the wrong device. | Bind exact tag bytes to a previously discovered peripheral. Keep location history independently of BLE. No RFID event creates a command route. Use a separate registry per namespace. |
| Medium | Equal tags on different reader numbers shared the previous time window. A reader counter has no ordering meaning across devices. | A reader change restarts the sample sequence. Last location uses the host date with the station ID and reader number retained separately. Interleaved readers do not maintain independent lap histories. |
| Medium | Leaving the old detail disconnected the reader, losing observations while inspecting a Cube. | Navigation retains the station connection independently on non-Watch platforms. Disconnect it explicitly or background the app to release it. A dropped reader requires manual reconnection. |
| Medium | An app had to duplicate service registration and report-building code. | Added circuitCube and rfidStation registration factories, a shared FacilitySystem and an optional FacilityStatusProviding hook for custom read-only data. Inject an explicit PF consumer to forward reader samples. |
| Medium | A change anywhere in the current report can invalidate a review, including telemetry unrelated to power. | Conservative rejection avoids acting on an obsolete report. If reviews expire frequently on busy layouts, measure this before separating telemetry and command revisions. |

## Earlier stack and UI

The original Jove’s Landing factory registered BLE, Bonjour, PF and station services in one place. SBJLego provided the motor, light and RFID conventions. The new factory retains typed scanner registration and explicit transmitter selection. The sample uses the original station component 1, category 0, subcategory 0 and feedback channel. Custom layouts can supply another address or location resolver.

Explorer keeps the existing scrub controls, gauges, Crown, TV buttons, battery request and fixed stop action. Motor panels now include an idle adjustment, calibrated command, delivery evidence and measurement when supplied. The browser distinguishes reader, Cube and inspection rows. Last sightings remain visible without a connected Cube. The assistant has system scope even when the detail is empty.

The old display matrix, camera views, train artwork, building-specific motion rules and installation roster stay outside this sample. Bonjour and PF registration remain available in the libraries. Explorer does not invent a transmitter, register a mock PF fleet or query every BLE service. A peripheral is still represented by one registered service. Only that service’s discovered characteristics are inspected.

## Verification

The review compared the earlier source, current host and transport paths. Static checks cover the manifest, test registrations, schemes, project references, internal documentation links and archive integrity. Swift compilation, macro expansion, XCTest, model inference and physical-device behavior need the Apple toolchain and hardware. Follow the system acceptance section of the package testing guide.
