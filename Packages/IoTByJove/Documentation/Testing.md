# Testing IoTByJove

Use the [shared test plan](../../../Testing.xctestplan) or open [Package.swift](../Package.swift) with Swift tools 6.4 and the sibling SBJLocalization and SBJStructure packages and their dependencies. On a supported Mac, run `swift test` from the package directory. All four test targets are part of the package. [IoTByJoveMacrosTests](../Tests/IoTByJoveMacrosTests/DevicePropertyTests.swift) verifies address derivation, independent subscriptions and signed payloads through the public macro.

## Automated coverage

| Change | Regression checks |
| --- | --- |
| Presentation | [Nomenclature tests](../Tests/IoTByJoveTests/Core/Nomenclature) check key uniqueness, state presentation and type defaults. |
| Address or payload encoding | [Core tests](../Tests/IoTByJoveTests/Core) check channel substitution, byte order, cursor bounds and counted payloads. [RFID tests](../Tests/IoTByJoveTests/Devices/RFID) exercise known reader bytes. |
| Control or feedback | [Property tests](../Tests/IoTByJoveTests/Core/Properties) cover initial feedback, reset, quantization and duplicate suppression. [BLE tests](../Tests/IoTByJoveTests/Transports/BLE) use simulated reads, writes, notifications and timeouts. |
| Request scheduling | [HTTP tests](../Tests/IoTByJoveTests/Transports/HTTP) exercise coalescing. [UART tests](../Tests/IoTByJoveTests/Transports/BLE/UART) exercise ordering, replacement and disconnect. |
| Power capabilities | [Cube coverage](../Tests/IoTFacilitiesTests/CircuitCube) exercises wiring validation, keyed commands, group inversion, selection and session replacement. [PowerChannelTests](../Tests/IoTFacilitiesTests/PowerChannelTests.swift) checks late completions, independent feedback and battery invalidation. |
| Facility lifecycle | [IoTFacilitiesTests](../Tests/IoTFacilitiesTests) covers typed matching, observation, identity, ownership, shutdown and control/feedback continuity using in-memory devices. |
| Vendor protocols | [IoTVendorsTests](../Tests/IoTVendorsTests) checks Circuit Cube identifiers, Power Functions command bytes and conversion of a short tag into a device UUID. |

## Checks with real services and peripherals

- Start, stop and restart Bonjour discovery. Verify that a disappearing endpoint leaves the list and returns when advertised again.
- Discover and connect the intended BLE peripheral. Observe a known value, request a fresh reading, disconnect and reconnect. Check that a single update produces one callback per retained subscription.
- Compare requested control, device feedback and physical behavior at known calibration points. Check that repeated equivalent levels do not cause extra writes.
- For RFID, compare repeated detections inside and outside the configured noise interval, tag removal and silence expiry with actual reader timing.

Record the device, firmware, platform and observed results separately from automated test results. See [umbrella testing](../../../Documentation/Testing.md).

[BLE isolation tests](../Tests/IoTByJoveTests/Transports/BLE/BLEIsolationTests.swift) exercise connection failure and retry, reentrant UART submission from response and timeout handlers, disconnection from a replacement callback and RFID task lifetime. On a physical peripheral, also verify a cancelled connection attempt and a second attempt after failure.

## Internal BLE boundary

[BLECentralTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLECentralTests.swift) submit commands and simulated callback values through the actual actor. They check exact identifier bytes, scan replacement, scanning independently of a connected session, rejection before readiness, session isolation, duplicate readings, ordered writes through a final stop, write completion, shutdown and per-producer ordering. Stream completion supplies the synchronization point without sleeps.

[BLEDiscoveryTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLEDiscoveryTests.swift) drive the central port without a physical radio. They check stopped scans, repeated starts, metadata updates, service filtering and stale results after restart.

[BLERadioTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLERadioTests.swift) inject a radio fixture into BLEClient. Queue preconditions cover construction, command execution and teardown. The tests exercise subscription replay, cached reads, duplicate acknowledgements, interrupted writes, cancellation, stale sessions, removal and client release. The terminal shutdown regression checks that the old inventory is empty, retained devices cannot reconnect, shutdown is repeatable, and a newly constructed scanner discovers and connects again. They also check that preview events cannot override a live or detached device and that two addresses under one owner keep separate callbacks and cached values.

CircuitCubeNameTests also verifies that the advertised CR/LF terminator is removed by BLEDevice.

On the IoT Explorer, start with the cube powered off. Pause scanning, power on the cube and confirm no new row appears. Resume and expect one row. Repeat pause and resume quickly. Known rows should remain. On non-Watch platforms, connect while scanning and verify discovery continues. Pause and resume with the device connected; if a second device is available, verify it appears without interrupting the active connection. Pause and disconnect, then reconnect and confirm scanning remains paused until explicitly resumed. Check that backgrounding stops discovery and foregrounding restores the requested scan state. Read battery voltage, test lights and motor with the motor unloaded, verify All Off, disconnect and reconnect. On Watch, check that scanning stops before connecting and resumes only upon returning to the list after disconnection.

With the motor unloaded, cancel a connection, reconnect, and read the battery again. Power the cube off during a battery request, verify disconnection and retry after power returns. Toggle Bluetooth during scanning and verify that scanning resumes. Confirm that repeated reconnects produce one response per battery request. Verify All Off on the hardware before leaving the app.

These tests do not establish CoreBluetooth callback affinity, physical write delivery or radio operation while the main actor is busy. The production adapter requires separate checks for those behaviors.

## UART acceptance

[UART lane tests](../Tests/IoTByJoveTests/Transports/BLE/UART/BLEUARTLaneTests.swift) inject deadlines and feedback, exercise cancellation and queue limits, and check that a silent peripheral cannot hold up another one. The radio fixture also drives the public UART facade through a managed BLEDevice, including a disconnect with active and queued calls.

### Milestone 5A continuous input

Run `swift test --filter BLEUARTContinuousInputTests` on macOS with the package toolchain. The [continuous input tests](../Tests/IoTByJoveTests/Transports/BLE/UART/BLEUARTContinuousInputTests.swift) use synthetic payloads and require no peripheral. The public API test checks the actual write sequence and callback values. The lane tests inject events and check write identities and exactly one outcome per request.

For coordinated zero input, the motor and lighting requests each keep their original queue position. An intervening unkeyed read stays between them. Later motor input can replace a pending motor zero while the lighting zero remains queued. The tests also exercise bursts, admission at capacity, separate owners, timeout, cancellation and lane closure.

This characterizes two ordinary keyed updates. The queue tests do not establish physical output or response attribution beyond the drain interval.

### Milestone 5C continuous controls

[CircuitCubePowerTests](../Tests/IoTVendorsTests/CircuitCube/CircuitCubePowerTests.swift) checks signed motor commands, clamping and grouped lighting bytes in either port order. Repeat the following with an unloaded motor on physical hardware.

1. Sweep lights and check that the motor stays still. Move the motor from 0 to 24%, then 25%. Return to zero before testing reverse. The displayed percentage tracks input even inside the dead zone.
2. Change both controls rapidly while requesting battery voltage. Check that changing one output leaves the other alone. Only the battery button should wait for the reading.
3. Use All Off during a burst. Verify both controls and physical outputs reach zero. Then change just one control and check that the other remains off.
4. Exercise the watch Crown and its All Off button, the TV step buttons and the sliders on other platforms. Done dismisses the editor without another send.
5. Disconnect while moving a control. Verify stop and reconnect without replay. Repeat with backgrounding. Acknowledgement alone cannot establish physical output.

### Hardware checks

On each Explorer platform, reset once while scanning and once while paused. Check that selection clears, the list is repopulated by fresh discovery and reported labels still resolve. On platforms supporting multiple sessions, repeat with multiple connected devices; verify that normal stop requests precede teardown. On Watch verify single-connection navigation still applies. Background during reset and check that discovery resumes only upon returning to the active list. Verify physical equipment outputs; scanner teardown alone does not confirm a stop.

On an unloaded Circuit Cube, read the battery repeatedly. Alternate power changes and Read Battery, then use All Off and check the physical outputs. Verify that a motor acknowledgement is never displayed as a voltage. Power off during a request, reconnect, and check that a fresh read succeeds without old commands replaying. If two cubes are available, keep one silent while querying the other through the same BLEClient. Measure timeouts and verify the physical stop separately. A nil reply cannot prove whether a command reached the cube.

## Connection progress and errors

Check progress filtering with BLECentralTests and failure propagation with BLERadioTests and BLEDeviceTests. IoTNomenclatureTests checks state labels and symbols. On hardware, connect and read the battery, cancel during setup, retry, then power off an idle connected cube. Check that cancellation reports no failure, loss reports a failure, and a fresh attempt clears it. Fast connections may skip visible progress labels. Verify that no additional radio exchanges or notification waits are required.

### Presentation checks

IoTNomenclatureTests checks connection progress, failure wording, diagnostic separation and write outcomes. CircuitCubePresentationTests checks port labels against protocol values and the service name against the device title.

In IoTExplorer, check that VoiceOver announces the control name and current percentage. Try negative motor power, zero and full power, including the Digital Crown on watchOS. Check that a battery reading uses two fractional digits with the current decimal separator. Verify scanning, connection, continuous control and All Off on hardware.

### Milestone 5D name verification

Run CircuitCubeNameTests for exact R3 framing, length, normalization and name parsing. On an idle cube with outputs off, use Read Name and record the original. Edit without applying and check that the heading stays unchanged. Try an embedded equals sign and a 21-character name. The name is filtered and truncated before transmission; a draft that becomes empty must not issue a write. Check that the verified name appears in the editor and device list. Apply a short name such as Train_7, then a 20-byte name such as 12345678901234567890. Compare Read, the heading and the advertising name after a power cycle and fresh scan. Reconnect and compare the API field after the automatic name query; advertising alone cannot establish persistence of the vendor name. Record short and full-length results separately. Restore the original name and repeat the read. Check that power adjustments still work without Apply.

### UART completion and Circuit Cube integration

Run BLEUARTExchangeTests and CircuitCubeExchangeTests together with the existing UART lane, continuous input, managed radio and vendor suites. Exercise both types of transport completion, ignored feedback, failure, replacement and disconnect. Check that all write outcomes permit bounded rename readbacks while connected, with a verified read overriding a failed write and failed verification retaining its original diagnostic. A stale first response followed by the new name verifies without a second write; perpetual mismatch is bounded and reports the last observed name and write diagnostic, if any.

Start with the normal app configuration. Repeat the continuous control, voltage, name read, rename and disconnect checks with the Xcode scheme launch argument `-CubeWriteOnlyPower`. Use an unloaded motor. Record the firmware, which mode was used, any delayed replies and whether the physical outputs stopped. Remove the argument to return to the original pacing. If a cube emits status packets after power commands, keep the default. In particular a delayed status could resemble a rename or stop acknowledgement.

### Device names

BLERadioTests covers source precedence, blank updates, repeated discovery, explicit name retention and clearing. BLECentralTests checks that a closing or superseded connection cannot change the current name.

On hardware, start with a new client and note the scan row. Connect and compare Advertised and CoreBluetooth with the Cube value after Read Name. Check that a verified rename updates only API name and survives disconnect and rescan in the same client without adding a second row. Set and clear a Reported name; verify that no vendor write occurs and it persists across Explorer relaunch. Relaunch and compare again. Bluetooth names may differ from the stored module name. Verify that editing a draft sends nothing before Apply.

With a cube advertising Hello and CoreBluetooth reporting Tenka, verify the scan row and heading display Hello until an API name becomes known. Opening the name editor reads the vendor name automatically; Read refreshes it. The API diagnostic should appear only after a successful read or verified rename (or a valid mismatch readback). An unsuccessful read must leave the draft intact. Verify that a successful rename does not change a separately configured Reported name.

### Characteristic identity and inventory

BLECharacteristicIdentityTests covers stable composed bytes, label-independent equality, short and expanded UUIDs, invalid input, prefix collisions, inventory capabilities, duplicate entries and name cleanup. BLERadioTests exercises service isolation, cache separation, explicit writes, subscriptions and inventory lifetime through the simulated radio.

On a Circuit Cube, verify the original service and TX/RX UUIDs, scan name, connection, motor and lighting, battery read, verified rename and stop. With a peripheral advertising 180F, connect using the explicit service initializer, request 2A19 and confirm the level on the expected route. Repeat after reconnect.

## Characteristic operations

BLEDeviceTests covers mode selection, unavailable transport and replacement under backpressure. BLERadioTests checks read admission, cache delivery, duplicate completion suppression and teardown. On hardware, exercise continuous Circuit Cube output, stop at zero, read the name and reconnect. Verify the final stop survives rapid input.

## Notification lifecycle

BLERadioTests covers shared listeners, replacement tokens, independent cancellation across addresses, release of the final token, activation reversals, unsupported updates, indication capability and transport errors. The fixture models the initial read separately from UART responses.

On Circuit Cube, connect and immediately use Read Name. Repeat after reconnect and after a power cycle. Check motor and light output, including stop. Record any first-read failures with the notification state and received bytes. On an indication-only peripheral verify delivery, then cancel the last listener and verify deactivation.

## Service recovery

BLECentralTests exercises duplicate invalidations, premature readiness, stale values and acknowledgements, rejected commands and disconnect during recovery. BLERadioTests simulates a replacement service with changed capabilities, cancellation while recovering, discovery failure and interrupted UART traffic. It checks that a new UART exchange succeeds without an initial read.

For hardware validation use a peripheral that changes its GATT services while connected. Invalidate the selected service and verify discovery on the same link, one update per retained listener and no repeated control command. Remove the service and verify the disconnect diagnostic. A Circuit Cube power cycle tests reconnect separately.

## Submission and radio diagnostics

BLECentralTests checks exact and excessive payload sizes and injects expiry before a late acknowledgement. BLEUARTLaneTests drives the production port through pending activation, feedback before submission, a reply before acknowledgement, failed activation and typed failures. BLERadioTests checks manager state mapping, requested scans, cache retention after errors and recovery. IoTNomenclatureTests checks presentation.

On Apple hardware run the package tests and build IoTExplorer for the supported platforms. Toggle Bluetooth with scanning requested and check automatic resumption. Connect, read the name immediately, verify battery, continuous motor and lighting control, zero, disconnect and reconnect. Check a 20-byte name on a device with a known write limit. With a controllable peripheral, hold flow control, emit an unrelated value, then release the write. Confirm that only the subsequent reply completes it. Delay a direct acknowledgement beyond 30 seconds and verify a single failure followed by correct callback ordering. Inject a failed read and verify recovery on the next value.

## Circuit Cube profile acceptance

Start with the default train and unloaded motors. Confirm the original name, connection and battery behavior. Check motor requests of 24, 25, −24 and −25 percent. Expect zero below the threshold and movement commands at the boundary. Adjust lighting while the motor is active. Check All Off during rapid changes, explicit disconnect and reconnect. On Watch, Back also requests a stop and disconnect; elsewhere it preserves the session. Verify outputs physically after each stop. Repeat with the write-only launch flag where supported.

Power down before rewiring. Rebuild with each [profile](PowerCapabilities.md). Confirm that the second independent motor does not change the first, the coordinated pair turns in opposite directions and the lighting profile never requests reverse. Check the watch Crown and TV controls. The tests cover command construction and session state, while actual device motion, Bluetooth timing and the physical stop require hardware.

## Power Functions and reviewed commands

- Run [PF tests](../Tests/IoTFacilitiesTests/PowerFunctions/PowerFunctionsTests.swift) for exact tag identity, profile expansion, route loss, inversion, repeat stops and removal. Run the reader tests for equal packets and independent subscriptions.
- With an unloaded PF setup, verify the chosen transmitter, direction, threshold, lighting and zero on each port. Remove a reader independently from the bridge. Verify that a disconnected bridge rejects power.
- On a supported Cube destination ask for current requests, then ask to stop all outputs. Reject once and check for no write. Change a setting during review and verify the old proposal cannot act. Repeat across reconnection. Approve a fresh proposal and verify the same behavior as manual All Off. Check the hardware directly.

## Explorer acceptance

1. Check the shared package scheme and all four test targets. The radio fixture checks the public inventory, read capability, duplicate UUID handling, standard battery decoding and disconnect. DeviceReportTests checks manual selection, detached JSON round trips and zero writes from inspection.
2. With an advertising Battery Service or Device Information peripheral, open a row, request a readable value and compare the decoded result with cached bytes. Verify that viewing a row alone produces no read or subscription. Confirm no motor, rename or assistant command appears on an inspection-only connection.
3. Run the Cube checks above with the same train wiring. Verify that disconnect clears the inspector, the system assistant survives a change of selection, and a stale proposal cannot act. Try watch Crown and TV focus separately.

## System acceptance

1. On supported Apple hardware ask which devices are present before opening any detail. Compare names, connection state and selection to the browser. Verify disconnected devices expose no command route.
2. With a motor unloaded, request zero and change idle from 25 to 30 percent. Verify no additional motor write. Check ±29 and ±30. While requesting ±29, move the threshold below and above 29 and check immediate reapplication with the same replacement key. Check that the default is restored on reconnect. Confirm a battery read after connection and periodic reads approximately 30 seconds apart; verify polling stops on shutdown.
3. Ask for a system stop. Reject once. Approve a stale proposal after a manual adjustment and verify no write. Review a fresh proposal, verify its targets, then check the hardware. A single-device request must never be broadened to a fleet stop.
4. On a non-Watch platform, pair a Cube tag at the station. Select another device or return to discovery; verify the docking station remains connected. Power off the Cube, pass its tag, and confirm that the location changes without a new BLE connection. Pass an unknown tag and verify it cannot claim that Cube. Change reader number and verify a new pass sequence.
5. Background, relaunch and verify the saved assignment. Disconnect the reader and confirm no new sightings. Forget the tag and verify it disappears after relaunch.

## Additional vendor checks

1. On an unloaded Jove Express, confirm that opening the controller sends no power or calibration commands. Compare signed motor feedback with small positive, zero and negative requests. Stop twice. Check motor calibration stays locked until zero feedback.
2. Check Christof exposes lights and the separate sensor reading. Verify a dimmer change causes no PF transmission. Disconnect and reconnect and verify old controls stay inactive.
3. On the Docking Station, verify the matrix editor is embedded in the control pane without a separate editing sheet. Before the first edit, check that delayed frame feedback populates the editor. Present an RFID tag while editing a corner pixel; verify that new feedback does not overwrite a draft, the report shows only reported feedback, the display changes only on Apply, and RFID observations continue. Load reported frame to discard the draft and resume following feedback.
4. With an opt-in ESP host, check discovery issues no capture request. Request one image, then drag brightness quickly and check the final intensity. Exercise an HTTP failure and verify the control reports the failure.

## Explorer layout and name sources

Check the disconnect and All Off actions in the gauge rectangle corners (tap the background and corners of the button, not only the glyph; verify pressed, disabled and keyboard/remote focus states), adjacent speed and idle scrubbers in a separate card, and the assistant below the navigation area at compact and wide window sizes. Check battery thresholds at 30%, 60% and 90%, low-battery color below 50%, and the bulb fade. Heartbeat pulses only after a valid battery response. DeviceNamesTests, CircuitCubeNameTests and DeviceReportTests cover independent name sources and precedence.

DeviceNamesTests now also checks independent read-only/write-only capabilities, verified and mismatched writes, blank normalization, and rejection of stale completions after rebinding. Check that a BLE peripheral name update leaves the initial hardware field immutable, the report and toolbar share the same display name, and the status footer does not resize when text appears or disappears.

Verify native split navigation on macOS and iPadOS (discovery, controls, independently dismissible report inspector) and compact iOS and tvOS (selection opens controls, Device Report opens a sheet, dismissing the report keeps the session). On all non-Watch platforms, connect two devices, switch between their controls, pause/resume discovery, and verify both retain independent output and feedback state. Return to discovery and verify both remain connected; explicitly disconnect one and verify the other stays connected and responsive. Background the app and verify shutdown is requested for both.

On Watch, use the single NavigationStack destination. Confirm discovery stops before connecting and does not resume while opening or dismissing a report, name editor or Crown adjustment. Navigate Back during connecting, and again when connected; verify the session releases, the next device remains unavailable until transport disconnection, and requested discovery resumes on the list. Repeat using explicit Disconnect and radio loss. Verify a manual scan pause survives a device visit and backgrounding; confirm the RFID report has no redundant browse action on any platform. With two peripherals available, verify they cannot become connected simultaneously from Watch. On a first launch the report should be hidden; resize discovery, the report and AI transcript, check that primary content begins below the toolbar, a long transcript and pending review stay within the lower native split pane, and the compact composer remains visible, change visibility, quit and relaunch to check restoration. Check native keyboard inspector commands on Mac. A compact report sheet should not be restored over discovery. With AI unavailable, check the assistant has only a fixed-height status line. With AI available, check pre-acquisition status arrives once, live status appears in transcript order, and no duplicate status row or model request is generated. Verify background shutdown and reviewed all-off commands remain unchanged.

Characteristic nomenclature tests exercise service-qualified metadata on a discovered characteristic, default preservation, explicit overrides, unknown UUID fallback and unchanged access flags and values. The Cube test checks that the command and response descriptions use the existing UART identities and that a custom application description survives adapter creation. On a connected Cube, confirm the report shows the UART names, UUIDs and unchanged raw data; repeat with a Jove controller and RFID/display station.

The Cube shared-API rename regression uses a hardware-independent peripheral to exercise name read, exact rename bytes, acknowledgement, readback and distinct name-source updates through the vendor adapter and UART queue. The concurrent-read regression requests battery telemetry and an independent name refresh during the rename verification delay and checks that both follow the complete rename exchange. Confirm the same operation on a physical Cube, including under automatic battery polling. If the device still returns its old name, launch with `-CubeNameTrace` and `-BLEUARTTrace` and capture the vendor trace and actual CoreBluetooth write, completion and raw feedback. The latter opt-in logs raw device data. Exercise binary and line-framed acknowledgements, silence, unexpected responses, write failures, delayed persistence and separate submission/response deadlines. The simulated packets are regression fixtures, not captured hardware evidence. Do not substitute the unverified legacy equals-prefix command.

Matrix editing regression tests exercise continuous painting and erasing, fast stroke interpolation, out-of-bounds input, two-axis fractional drag movement, wrapping and blank-fill shifts. The register test distinguishes local drafts, explicit transmission and subsequent independent feedback. On a physical display check the read-only view follows reported frames, opening/editing/export never writes, Apply emits one 12-byte frame, and subsequent feedback updates only the read-only view until the editor explicitly loads it. Exercise drawing and moving on macOS and touch platforms; verify individual pixel buttons and directional controls on Watch and TV.
