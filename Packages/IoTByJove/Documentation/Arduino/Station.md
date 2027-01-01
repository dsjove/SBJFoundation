# Station: Phase 1

## Ownership and lifecycle

The application owns the facility registry, including registered tags and matrix
images. IoTExplorer stores the authoritative state in an SBJDocuments installation
package. Only the station projection (UID and matrix bytes, plus the station's
own saved idle matrix) is transmitted, not
names, PNGs, logical bindings or sighting history. See the
[facility registry](../IoTFacilities/Registration.md).

Open Facility Registry from the discovery browser. Register a discovered logical
facility, an offline facility or an observed RFID tag; edit its optional matrix
image there. A registered tag without a custom frame uses the generic fallback.
The station controls' Apply requests an animated display frame only, while Draw
requests a transient direct frame. Neither edits the application registry.
Removing an RFID registration removes it from the next authorized full snapshot.
Legacy firmware edits were not authoritative and cannot be recovered from the old
sketch; the old config logos below remain migration references only.

BLEComponentScope.onConnection is backed by BLEDevice.observeConnection. It fires
on MainActor after inventory installation and transition to connected, and observes
loss and rediscovery. The device-managed station adapter synchronizes after readiness
only when the installation has authorized this logical station as a recipient and a
complete document revision has been saved. The initial authorization is explicit in
the main station controls because a full snapshot replaces the existing persistent table: even
an empty snapshot is a meaningful operation. An unavailable document or unapproved
station sends nothing. Disabling publication stops pending updates without erasing
the already saved station table.

Application changes coalesce to the latest full snapshot while one transfer is in
progress; RFID feedback does not trigger publication. The adapter is
invalidated with the component scope. The main controls show persistent save result or failure;
Republish registry or reconnect reasserts the saved application's truth. The EEPROM copy
continues working independently of the app. A saved acknowledgement in
Explorer includes the number of tags in the confirmed table; seeing a tag in
the application alone does not establish that it has been written to onboard memory. The idle-image packet requires the
updated firmware; older firmware rejects that transaction without replacing its
existing RFID table.

The firmware’s train-presence composition owns the silence timeout independently of the registry.
Explorer can read or explicitly change the timeout in the main station UI; it
never writes a timeout merely because it connects. The station stores the
setting in its UNO R4 EEPROM (12 bytes from the configured address), not the
application-owned registry. Only changed valid requests write EEPROM, in the
scheduler outside the BLE callback, and the value is read back before becoming
active. A missing/damaged setting uses the 60-second default. A previously saved setting,
including 180 seconds or zero, is retained. An interrupted
EEPROM write can lose the previous setting; the validated fallback keeps the
reader operational. No tag history or scan traffic is written to EEPROM; only changed registry snapshots, explicit timeout settings and button-triggered optical calibration are saved.

## Wire contract

Service UUID: `00000000-5472-6169-6E20-53746174696F` (namespace is the
first 12 bytes of Train Station). The first four UUID bytes are replaced with
the following hexadecimal addresses.

| Address | Role | Value |
| --- | --- | --- |
| 07020000 | Existing matrix property, read/notify/write | 12-byte logical matrix; animated command |
| 07020101 | Direct matrix write (with response) | Same 12-byte frame; cancels animation and displays immediately |
| 01000002 | Existing RFID feedback | Reader UInt32 LE, timestamp UInt32 LE, length UInt8, UID (length zero on expiry) |
| 01010000 | RFID reader timeout, read/notify/write with response | UInt32 LE seconds; 0 disables silence fallback, default 60, max 4,294,967 |
| 01020002 | Existing docking feedback | 0 none, 1 passive, 2 charging, 255 unknown/unavailable |
| 01000101 | RFID registry command, write with response only | Transaction packets below |
| 01000102 | RFID registry status, read/notify | Token UInt32 LE + status UInt8 |

Matrix bytes are three UInt32 LE words, bits MSB-first inside each word, pixels
row-major. Physical flips remain firmware-only. The feedback characteristic
publishes the latest accepted logical target; it is not a physical measurement
or indication that the animation has finished. Short matrix writes are rejected;
an invalid legacy property write restores the canonical logical frame.

Live drawing uses a separate command property to preserve the legacy wire
format. The Swift display serializes writes, keeps only the latest waiting live
frame, asks for the ATT response, then waits 50 ms before the next frame.
No individual pixel packet, no growing backlog, no UART. Apply shares this
serialization; it is still animated. Refresh/export are local. Sketch and Move
edit locally; selecting Draw makes edits direct. Draw is unavailable for older
station firmware. Switching modes alone does not transmit the draft. RFID-driven transitions can interrupt
a live preview when a new sighting occurs; a subsequent live frame cancels
the transition. There is no arbitration lease for a drawing session.

### Train presence

`TrainPresenceController` samples the RFID reader, docking adapter and optical
adapter in one cooperative scheduler task (the existing 20 ms reader cadence).
`TrainPresence` owns the combined evidence, silence timer and departure grace.
`RFIDDetector` still owns SPI polling, read validation, cooldown and recovery.
The original seven GATT characteristics, registration order, UID encoding,
startup publication order and matrix callback remain unchanged. No new BLE
service/characteristic or application timer is required.

| Source | Positive | Negative / unavailable |
| --- | --- | --- |
| RFID | Valid UID is definitive arrival; selects the frame and restarts silence clock | No read is not departure; reader failure recovery stays in the reader |
| Docking | Debounced Passive or Charging is definitive presence | Debounced None is definitive absence from the docking contact; unknown supplies no evidence |
| Optical | A debounced blocked beam suggests presence | All enabled beams must be clear; unavailable/calibrating evidence is unknown |

A positive sustained reading holds the current selection regardless of RFID
silence. Light alone is suspected presence; neither light nor docking can
invent an RFID identity. After an occupied level clears, use a 3-second
departure grace to bridge gaps between independent sensors as a train moves.
A new scan or any occupied sensor cancels departure. A clear sensor that
never detected the current train cannot cancel an RFID arrival. If departure
evidence becomes unavailable, return to the silence fallback with a fresh
clock. With no sustained evidence, a valid scan starts the existing
configurable absence interval (60 seconds by default; previously saved
values retained). Unknown is neither positive nor negative.

On expiry, a current UID is cleared exactly once using the existing nine-byte
RFID feedback packet. Its local callback restores the station idle frame even
with BLE unavailable. A same-poll arrival wins over expiration. A departure
after measured physical presence uses the grace even if the silence fallback
is zero; zero disables only inference from silence. Changing the setting
re-evaluates elapsed silence, not elapsed time since the write. Unsigned
elapsed timing handles millis rollover.

The supplied configuration enables RFID only. Docking and both optical inputs
are disabled through typed pin traits; the hardware is not initialized or
sampled. Docking reports Unknown. Enable actual hardware only after verification:
- Docking: supply a real input pin, calibrated passive/charging thresholds
  and a defined unplugged voltage. The default debounce is 250 ms.
- Optical: one or two focused beams; give each enabled beam its ADC pin,
  measured range, blocking polarity, hysteresis thresholds and maximum
  calibration noise. Occupied must persist 150 ms; clear 750 ms. A physical
  pull-up calibration button is required. Leave the track empty and beam(s)
  unobstructed, then press the button after releasing it once. The debounced
  press collects a nonblocking 1-second baseline; invalid or unstable readings
  are rejected. Calibrating/uncalibrated beams supply Unknown. Valid baselines
  are stored and read back in a separate EEPROM block starting at 3072.
  Increment the hardware configuration version if wiring or calibration
  parameters change. Boot does not rewrite calibration.

The timeout property keeps its original reader-indexed address (reader 2:
01010200; detection: 01000202). It accepts exactly four LE bytes, restores
the applied value for malformed or out-of-range writes, and commits changed
valid settings outside the BLE callback. A verified readback becomes active;
failure retains the previous setting. The Apple reader disables its host
deadline and clears its current observation from the existing empty UID
feedback. The generic BLERFIDProducer still supports other readers' legacy
host timers. The combined presence state is local and available in USB serial
diagnostics, not an additional BLE property.

### USB serial diagnostics

Open Tools → PlatformIO → PlatformIO Serial Monitor in CLion (115200 baud).
The monitor timestamps and captures output to a log file. To capture startup,
open the monitor then reset the station. The firmware reports EEPROM initialization,
loaded/saved registration counts, rejected transfers, and timeout seconds.
On every valid scan (and expiry) it logs the RFID packet and chosen local
matrix target, including the registry count and the three logical frame words:

```
Registry EEPROM: loaded tags=2
RFID timeout (seconds): 5
RFID: 0-1520-4-C0.05.1F.3B
RFID display: registered (registry tags=2), frame: E07F0FD9 BCF3CF3C 63C63C63
RFID: 0-6520-0
RFID display: idle (registry tags=2), frame: 6009010 82042041 8090060
```

For an empty onboard registry, publish the current document once and confirm
EEPROM save success. The firmware repeats its boot report after three seconds
without blocking startup. Type `r` (or `?`) in the serial monitor at any time
to print the stored generation, live tag UIDs, received registry packet count,
last commit status, the last storage error and the sensor configuration and combined presence state. With optional sensors enabled, serial also reports stable evidence changes and calibration results. Each received BLE registry packet
and commit is logged; Explorer Debug builds also trace document saves and packet
acknowledgements. If the UID cannot be found, the firmware uses the built-in
question-mark frame and logs `unknown (?)`. The lookup and physical animation
are local; BLE reports the logical target as feedback, and repeated scans of
the same frame do not restart an in-progress transition. These serial messages
report the selected frame, not measured LED output.


### RFID snapshot

Every write fits a 20-byte ATT value. All multibyte integers are little endian.

| Packet | Layout |
| --- | --- |
| Begin | 0, token UInt32, count UInt8 (0…32) |
| Tag | 1, zero-based index, UID length (4/7/10), exact UID bytes |
| Logo | 2, same index, matrix 12 bytes |
| Idle image | 4, matrix 12 bytes (after all entries; optional for old senders) |
| Commit | 3, same token UInt32 |

Send Begin, then Tag and Logo for each entry in index order, then the station's
Idle image, then Commit. Older senders can omit Idle, which uses the legacy
diamond. An empty roster may still carry an idle image.
Duplicate/zero/invalid UIDs or a missing/misordered packet invalidate staging.
Only a complete matching commit may replace the live table. Begin resets any
incomplete transfer. The app requires a response to each packet and then
a token-matching persistence result (status 1 saved, 2 invalid, 3 storage error;
0 idle). Status is readable to recover a missed notification. ATT response
is not hardware or persistence confirmation. A registry with 32 entries has 67 writes;
ordinary station rosters should be far smaller. Capacity rejection is explicit.

EEPROM activity runs from the main loop after the BLE callback. The UNO R4 WiFi
provides 8 KiB of onboard data flash accessed through Arduino's EEPROM API.
No external SD module is installed on this station; the earlier SD assumption
has been removed. The registry stores two alternating snapshots at address
1024 and 2048, spaced by the R4's 1 KiB erase-block size. The timeout remains
at address 0 in its independent block. Each registry snapshot is at most
761 bytes: magic/version, generation, count, the 12-byte idle logo, UID
length + padded 10 UID bytes + 12 logo bytes per entry, and CRC32.
Version 2 includes the idle image; the encoder's earlier v1 format remains
decodable and uses the legacy diamond. No actual migration from SD files is
needed for this station. The app publishes its saved authoritative table once
after uploading the EEPROM firmware.

The inactive block is written with one bounded EEPROM.put, then independently
read back and validated before the new table is activated and success is sent.
On boot the newest valid generation wins (including wraparound). Unchanged
verified snapshots do not rewrite memory. Separate erase blocks and CRC detect
many interrupted writes; not every possible flash or power-loss fault can be
excluded. If read-back fails, the prior in-memory table remains and no success
is reported. The USB serial log identifies the persistence failure.

On a cold boot with no valid snapshot the registry is empty. The boot display
uses the saved station idle image, or the legacy diamond. A valid scan animates
to its registered image, or the built-in question mark on a miss. The most
recent scan remains selected until a next scan, station-owned presence expiry or reboot.
Registry commits re-evaluate the current selected image if its configured
value changes; unrelated edits do not interrupt the current display.

## C++ review

| Finding | Phase 1 resolution |
| --- | --- |
| Matrix flip branch read uninitialized UInt32 words through bit operations | Zero-initialize target array; host corner tests exercise both flips and inversion |
| Matrix BLE writes ignored payload length | Validate length and returned byte count; restore canonical property on invalid animated input |
| Matrix callback dereferenced a nullable callback, conflating display edit with registration | Remove callback; only valid registry commit can edit associations |
| Animation could carry on over direct drawing | Cancel task and load target immediately in direct path |
| Docking cached state never updated | Update before notification, emit changes only |
| TaskThunk used AND in null-pointer check | Correct to OR |
| RFID UUID tail retained old bytes, encoding left tail uninitialized | Clear arrays; compare count and canonical UID; validate MIFARE lengths |
| Absolute cooldown deadline broke at millis rollover; reinit couldn't happen before first read | Use elapsed unsigned time, initialize inactivity baseline |
| RFID constructor did not explicitly initialize SPI | Set RC522 CS inactive and initialize SPI before the reader |
| UUID generated with sprintf and an invalid override copy length | Bounded ASCII hex encoding, stable deployed namespace |
| BLE init failure spun forever | Stop BLE poll on failure; keep offline station behavior |
| Station has no SD module | Use built-in EEPROM for the registry; no external storage dependency |

Unresolved hardware design points: the legacy docking pin and thresholds
were never verified and are disabled in the default traits. Configure an
actual analog pin with verified passive and charging thresholds only after
validating the hardware and its safe, defined input voltage when unplugged.
Do not guess a pin or change a charging power circuit without checking wiring. The old single
scheduler/single matrix static callback assumption is valid for one station;
do not instantiate several displays or schedulers in one sketch without
refactoring. RFID remains sighting-based; configured local docking and optical feedback supply independent levels to the train-presence controller. In the
old Apple RFIDProducer, 180 seconds of reader silence cleared the current
sample on the host. The Arduino train-presence composition owns that timeout; the 3000 ms
Apple repeat threshold still counts new passes for observations. Firmware's
800 ms cooldown and 30-second reader reinitialization are unrelated to
expiry. Explorer displays Unknown when current feedback clears, while the
station restores its durable idle image independently. There is no
BLE pairing/authentication addition in this phase; trusted local clients only.
The animation uses several KB of stack in a 32 KB RAM MCU; measure actual peak
and firmware size in the real board build. EEPROM block programming can delay scheduler polls during a commit; measure timing on the real board.

## Legacy logo migration reference

These values are from the supplied config, not a firmware-side default registry.
Explorer Debug builds import the two rows once into the application installation
if the RFID is not already registered. Release builds do not seed them.
The rows are unbound, with no invented labels; associate them with the correct
logical facilities as needed. The all-zero fallback row remains the unknown-tag
logo rather than a registration. On a Debug station's first ready connection,
Explorer seeds its own logical facility record with the old idle diamond
(`06009010 82042041 08090060`) if no matrix is already registered.
The independently saved per-station seed marker prevents reseeding a deleted
record. This does not grant publishing authorization.

| UID | Matrix words |
| --- | --- |
| C0 05 1F 3B | E07F0FD9 BCF3CF3C 63C63C63 |
| F0 BE 1F 3B | 20440280 1801A658 6149230C |

## Verification

Host C++17 tests: in PlatformIO Project Tasks select **native → Test** (or
`pio test -e native` for CI); verify matrix flips, final
animation target, UID lengths, wire vectors, replacement/empty table,
interrupted/malformed packets, duplicate tags and CRC corruption; reader timeout tests cover one-shot expiry, rescan,
shortening/extension, zero, rollover/saturation, exact write bytes and
corrupted settings. Sanitized
core run passed with leak detection disabled (container limitation). The
entire sketch also passed a host C++ syntax check using temporary API stubs,
which is not a board compilation. Swift vendor tests cover matching byte
vectors, pending-live coalescing, lifecycle readiness and persistence status.
They must be run on the user's Swift 6.4/Xcode environment with sibling packages.
The integrated build configuration parses and the Renesas platform installed;
target toolchain and native test dependency downloads timed out, so no
PlatformIO target build or actual PlatformIO Unity run is claimed. All three
converted host test groups passed with a temporary assertion shim (not the
Unity runner), and relocation of the station C++ source was byte-identical;
the relocated source passed the same API-stub syntax check.

For the reader timeout update, all four native groups passed with the
same assertion-shim approach under address/undefined-behavior sanitizers.
The complete station also compiled and ran under temporary simulated
Arduino, BLE, SD, EEPROM and scheduler APIs, exercising offline expiry,
repeated scans, disabled timeout, configuration readback and idle restore.
This is not a real UNO R4 build or hardware acceptance.

Hardware acceptance:
1. Leave docking disabled unless its analog wiring and thresholds have been verified. Compile/upload using real UNO R4
   core, ArduinoBLE, TaskScheduler, MFRC522 and built-in EEPROM.
2. Connect Explorer to old firmware: only Apply enabled. New firmware:
   characteristic inventory includes direct write and registry endpoints;
   test an asymmetric corner pattern and correct X/Y mount orientation.
3. Select Draw, drag rapidly, shift, randomize: final image matches
   draft, no transitioning between direct frames, no unbounded queue. Select
   Sketch or Move; confirm changes remain local until Apply. Verify animated
   Apply while an earlier live frame is in flight, and RFID transition.
4. Assign real tags; customize their logos and the station's own idle image.
   Verify main controls say saved, then scan each and see the correct image.
   Power-cycle station without app: its registered idle image appears first,
   then each scanned tag displays its saved logo. Forget one tag and verify unknown
   fallback after replacement and reboot. Empty app table removes all tags
   but retains the station idle image. After 60 seconds undocked with the default setting, verify the app labels
   the RFID as Unknown while firmware restores the idle image.
5. Test interrupted app transfer and reboot before a complete commit; the
   prior snapshot remains usable. In host tests inject a torn inactive block
   write, read-back failure and corruption, and verify old or validated new
   snapshots, not an incompletely decoded table. Confirm repeated identical
   publication does not write and timeout changes leave the registry intact.
6. Set timeout to 5 seconds in Explorer, verify reported value, disconnect,
   scan and time the idle transition. Re-scan before expiry and verify it
   extends the deadline. Set zero and verify no silence timeout. Power-cycle, confirm
   the saved setting, change the timeout back to 60 and check that no
   registry republish is required. Reconnect after offline expiry; the RFID
   read must be empty and the matrix feedback must be the idle frame.
   Shorten an active deadline and verify immediate expiry if already elapsed.
   Verify RFID cooldown, docking feedback and BLE reconnection/rediscovery.
   With the default disabled configuration, confirm docking is Unknown and
   RFID expires normally. Test the following only with verified docking
   hardware explicitly configured: with a scanned train, hold Passive and
   Charging for longer than the timeout, switch between them, and confirm the
   tag and matrix remain.
   Undock and confirm the 3-second departure grace (redocking or a blocked
   optical beam cancels the expiry). Verify a measured departure also expires
   when the silence setting is zero. If the departing sensor becomes unknown,
   verify a fresh silence fallback instead.
   Dock without scanning a tag and verify no tag identity is fabricated.
   Repeat without an app connection, and verify the configured docking pin
   actually reports None when no train is present.
   With verified optical hardware, calibrate on an empty track using the
   physical button, verify calibration survives reboot, then test short
   interruptions, sustained blocks, gaps and conflicting asynchronous inputs.
   Verify light-only detection cannot invent an RFID identity.
   Check latency on real R4 BLE/EEPROM; tune poll/50 ms pacing only from evidence.

The additional autonomous display regression passed all five C++ host test
groups under address/undefined-behavior sanitizers using an assertion shim.
The complete updated station also passed a simulated Arduino run with a
preloaded SD registry, both exact legacy UIDs, a repeated detection, an
unregistered UID, expiry and physical orientation, with BLE deliberately
unavailable. These simulations are not a target build or hardware check.
Apple-specific Swift tests, including name matching and atomic merges, need
execution in Xcode.


The EEPROM replacement adds a sixth native test group using the production
registry storage template and a simulated 8 KiB EEPROM. Under address and
undefined-behavior sanitizers it passed empty boot, saved/reloaded both known
tags, unchanged-write avoidance, interrupted write recovery, corrupt newest
slot fallback, empty snapshot, generation wrap and insufficient capacity
rejection. The timeout block remained untouched. Actual Uno R4 compilation,
flash write/read-back and power-cycle testing remain hardware acceptance.

The full updated firmware also passed simulated BLE registry publication,
read-back acknowledgement, unchanged publication, registered and unknown
tag display without the app, timeout restoration, serial registry report,
and interrupted-write recovery with timeout retention.

The docking-aware absence clock passed the seventh native test group under
address/undefined-behavior sanitizers with the assertion shim. It tests
passive/charging hold, departure, redocking, disabled/re-enabled expiry,
setting changes while docked, millis rollover and no synthetic tag identity.
The registered matrix test also checks a long docked hold and undocked idle
transition. Existing saved timeout values and EEPROM registry remain compatible.
The actual station source also compiled and ran under simulated Arduino, BLE,
EEPROM, scheduler, docking, RC522 and matrix APIs, verifying the feedback
and display hold through Passive and Charging, redocking, departure expiry and
no invented identity with BLE unavailable. Physical R4 sensor/scan timing and
Apple UI layout require acceptance on their respective devices.

The native station integration suite compiles the production station against
simulated Arduino peripherals. It checks that the supplied configuration
never samples an ADC input, reports unavailable docking feedback, and clears
RFID and restores the idle matrix with a simulated high ADC value. An explicitly
configured simulated sensor still reports None, Passive and Charging. The
fixture thresholds are simulated values, not hardware calibration.

### Sensor-refactor regression verification

The replacement refactor passed 13 native test groups with a temporary Unity
assertion shim under address and undefined-behavior sanitizers. Fused sensor
tests cover staggered arrivals, optical noise and calibration, docking hold
and departure, missing inputs, zero fallback, rollover, and cancellation of
departure when a sensor becomes unavailable. The production-station test
also checks known and unknown UID matrix frames and reader fault recovery.

A differential simulation against the restored pre-refactor station, with
both optional sensors disabled, compared the same scan/timeout/fault sequence
with BLE available and unavailable. All seven characteristic registrations,
3,810 RFID poll timestamps, four reader resets, 11 read attempts and 32 BLE
write timestamps/payloads matched exactly in each run. Neither optional
sensor performed GPIO reads. This is a host test with simulated peripherals,
not a measurement on a real Uno R4. Actual target compilation, physical RFID
operation and optional sensor calibration remain hardware acceptance. The
cause of the prior physical detection regression is not established.
