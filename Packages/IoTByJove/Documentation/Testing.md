# Testing IoTByJove

Use the [shared test plan](../../../Testing.xctestplan) or open [Package.swift](../Package.swift) with Swift tools 6.4 and the sibling SBJLocalization package. On a supported Mac, run `swift test` from the package directory. All three test targets are part of the package. [IoTByJoveMacrosTests](../Tests/IoTByJoveMacrosTests/DevicePropertyTests.swift) verifies address derivation, independent subscriptions and signed payloads through the public macro.

## Automated coverage

| Change | Regression checks |
| --- | --- |
| Presentation | [Nomenclature tests](../Tests/IoTByJoveTests/Core/Nomenclature) check key uniqueness, state presentation and type defaults. |
| Address or payload encoding | [Core tests](../Tests/IoTByJoveTests/Core) check channel substitution, byte order, cursor bounds and counted payloads. [RFID tests](../Tests/IoTByJoveTests/Devices/RFID) exercise known reader bytes. |
| Control or feedback | [Property tests](../Tests/IoTByJoveTests/Core/Properties) cover initial feedback, reset, quantization and duplicate suppression. [BLE tests](../Tests/IoTByJoveTests/Transports/BLE) use simulated reads, writes, notifications and timeouts. |
| Request scheduling | [HTTP tests](../Tests/IoTByJoveTests/Transports/HTTP) exercise coalescing. [UART tests](../Tests/IoTByJoveTests/Transports/BLE/UART) exercise ordering, replacement and disconnect. |
| Vendor protocols | [IoTVendorsTests](../Tests/IoTVendorsTests) checks Circuit Cube identifiers, Power Functions command bytes and conversion of a short tag into a device UUID. |

## Checks with real services and peripherals

- Start, stop and restart Bonjour discovery. Verify that a disappearing endpoint leaves the list and returns when advertised again.
- Discover and connect the intended BLE peripheral. Observe a known value, request a fresh reading, disconnect and reconnect. Check that a single update produces one callback per retained subscription.
- Compare requested control, device feedback and physical behavior at known calibration points. Check that repeated equivalent levels do not cause extra writes.
- For RFID, compare repeated detections inside and outside the configured noise interval, tag removal and silence expiry with actual reader timing.

Record the device, firmware, platform and observed results separately from automated test results. See [umbrella testing](../../../Documentation/Testing.md).

[BLE isolation tests](../Tests/IoTByJoveTests/Transports/BLE/BLEIsolationTests.swift) exercise connection failure and retry, reentrant UART submission from response and timeout handlers, disconnection from a replacement callback and RFID task lifetime. On a physical peripheral, also verify a cancelled connection attempt and a second attempt after failure.

## Internal BLE boundary

[BLECentralTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLECentralTests.swift) submit commands and simulated callback values through the actual actor. They check exact identifier bytes, scan replacement, rejection before readiness, session isolation, duplicate readings, ordered writes through a final stop, write completion, shutdown and per-producer ordering. Stream completion supplies the synchronization point without sleeps.

[BLEDiscoveryTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLEDiscoveryTests.swift) drive the central port without a physical radio. They check stopped scans, repeated starts, metadata updates, service filtering and stale results after restart.

[BLERadioTests](../Tests/IoTByJoveTests/Transports/BLE/Boundary/BLERadioTests.swift) inject a radio fixture into BLEClient. Queue preconditions cover construction, command execution and teardown. The tests exercise subscription replay, cached reads, duplicate acknowledgements, interrupted writes, cancellation, stale sessions, removal and client release. They also check that preview events cannot override a live or detached device and that two addresses under one owner keep separate callbacks and cached values.

CircuitCubeNameTests also verifies that the advertised CR/LF terminator is removed by BLEDevice.

On the Circuit Cube app, start with the cube powered off. Pause scanning, power on the cube and confirm no new row appears. Resume and expect one row. Repeat pause and resume quickly. Known rows should remain. Connect, read battery voltage, test lights and motor with the motor unloaded, verify All Off, disconnect and reconnect.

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

On an unloaded Circuit Cube, read the battery repeatedly. Alternate power changes and Read Battery, then use All Off and check the physical outputs. Verify that a motor acknowledgement is never displayed as a voltage. Power off during a request, reconnect, and check that a fresh read succeeds without old commands replaying. If two cubes are available, keep one silent while querying the other through the same BLEClient. Measure timeouts and verify the physical stop separately. A nil reply cannot prove whether a command reached the cube.

## Connection progress and errors

Check progress filtering with BLECentralTests and failure propagation with BLERadioTests and BLEDeviceTests. IoTNomenclatureTests checks state labels and symbols. On hardware, connect and read the battery, cancel during setup, retry, then power off an idle connected cube. Check that cancellation reports no failure, loss reports a failure, and a fresh attempt clears it. Fast connections may skip visible progress labels. Verify that no additional radio exchanges or notification waits are required.

### Presentation checks

IoTNomenclatureTests checks connection progress, failure wording, diagnostic separation and write outcomes. CircuitCubePresentationTests checks port labels against protocol values and the service name against the device title.

In CircuitCubeApp, check that VoiceOver announces the control name and current percentage. Try negative motor power, zero and full power, including the Digital Crown on watchOS. Check that a battery reading uses two fractional digits with the current decimal separator. Verify scanning, connection, continuous control and All Off on hardware.

### Milestone 5D name verification

Run CircuitCubeNameTests for exact R3 framing, length, invalid input and name parsing. On an idle cube with outputs off, use Read Name and record the original. Edit without applying and check that the heading stays unchanged. Try an embedded equals sign and a 21-character name. Apply should be disabled. Apply a short name such as Train_7, then a 20-byte name such as 12345678901234567890. Compare Read Name, the heading and the advertising name after a power cycle and fresh scan. Record short and full-length results separately. Restore the original name and repeat the read. Check that power adjustments still work without Apply.

### UART completion and Circuit Cube integration

Run BLEUARTExchangeTests and CircuitCubeExchangeTests together with the existing UART lane, continuous input, managed radio and vendor suites. Exercise both types of transport completion, ignored feedback, failure, replacement and disconnect. Check that a timeout permits one rename readback and a failed write permits none.

Start with the normal app configuration. Repeat the continuous control, voltage, name read, rename and disconnect checks with the Xcode scheme launch argument `-CubeWriteOnlyPower`. Use an unloaded motor. Record the firmware, which mode was used, any delayed replies and whether the physical outputs stopped. Remove the argument to return to the original pacing. If a cube emits status packets after power commands, keep the default. In particular a delayed status could resemble a rename or stop acknowledgement.

### Device names

BLERadioTests covers source precedence, blank updates, repeated discovery, explicit name retention and clearing. BLECentralTests checks that a closing or superseded connection cannot change the current name.

On hardware, start with a new client and note the scan row. Connect and compare Advertised and CoreBluetooth with the Cube value after Read Name. Check that a verified rename survives disconnect and rescan in the same client without adding a second row. Relaunch and compare again. Bluetooth names may differ from the stored module name. Verify that editing a draft sends nothing before Apply.

With a cube advertising Hello and CoreBluetooth reporting Tenka, verify the scan row, heading and initial draft all display Hello before Read Name. The Cube diagnostic should appear only after a successful explicit read or verified rename. An unsuccessful read must leave the draft intact.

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

On Apple hardware run the package tests and build CircuitCubeApp for the supported platforms. Toggle Bluetooth with scanning requested and check automatic resumption. Connect, read the name immediately, verify battery, continuous motor and lighting control, zero, disconnect and reconnect. Check a 20-byte name on a device with a known write limit. With a controllable peripheral, hold flow control, emit an unrelated value, then release the write. Confirm that only the subsequent reply completes it. Delay a direct acknowledgement beyond 30 seconds and verify a single failure followed by correct callback ordering. Inject a failed read and verify recovery on the next value.
