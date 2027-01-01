# IoTByJove

## Required reading

Read the [repository instructions](../../AGENTS.md) first, including their task-specific required reading. Use the [package README](README.md) as the shared documentation index. Read the owning architecture, interface, feature and verification guides relevant to the task before changing their contracts, implementation or tests. Open linked files directly from the checkout.

## Package-specific guidance

Keep permanent documentation in target-named subdirectories under Documentation, with cross-target guidance at its root. Keep sample composition domain-neutral. Treat IoT Explorer as the hands-on acceptance test for the public API and real operations; keep automated regressions in the owning framework test targets, not in an Explorer test target. Preserve deployed transport identities independently of display names.

- Keep CoreBluetooth discovery, connection, identity and communication in Sources/IoTByJove/Transports/BLE and Bonjour discovery in Transports/Bonjour. Keep shared discovery contracts and binary codecs in Core. Keep vendor references out of the base target and its tests. Declare recognized Bluetooth SIG assigned numbers as typed BLE identities; do not add vendor or application UUID assignments to the transport.
- Keep vendor wire protocols and their structural constraints and nomenclature in IoTVendors. Preserve explicit requests and read-only reported registers; structural discovery must not create a second hardware write path. Compose equipment in IoTFacilities using typed component roles and shared connection leases. Keep composition resolution free of I/O and invalidate dependent entries before removing their source components. Keep reusable equipment controls and SBJGauge in IoTFacilities. Keep only information-source integration and reusable assistant presentation in IoTAI. Reuse shared structural traversal, semantic navigation and AI lifecycle contracts; do not add parallel schemas or command review machinery. Declare operations and nomenclature at their owning layer. The host owns permissions, lifecycle and device operations; the base and vendor layers must not depend on AI. Preserve typed scanner factories and test shared ownership, rediscovery and feedback continuity.
- Place product-specific wrappers in Sources/IoTVendors and their regression tests in IoTVendorsTests. Check SBJLego and Jove’s Landing when changing public contracts.
- Keep addressing, control and feedback independent of CoreBluetooth. Use SBJLocalization for clamping, nomenclature and UUID conversion; use SBJStructure for transport value and live-model metadata and explicit validation. Opt live resource owners out of equivalence when identity or command history cannot be meaningfully compared. Use default content semantics for data and component models; override only when content has a domain-specific meaning; opt out for stateless/event values or recursive inspection that would cross a lazy resource or callback boundary. Keep explicit validation. Read [Structural modeling](Documentation/StructuralModeling.md) before changing annotations. Use Swift access control before structural exclusions. Keep implementation storage private and provide explicit initializers instead of widening access for synthesized memberwise initialization. Keep convention-based static nomenclature private unless a consumer needs the declaration directly; use type defaults, with explicit titles only for domain meaning or shared vocabulary. Do not turn a structural descriptor into authority to issue hardware operations. Keep RFID models independent of the reader adapter.
- Preserve hardware-verified wire bytes, timing, ordering, calibration and feedback semantics. Characterize existing behavior before changing it. Record any hardware checks that remain outstanding.
- Defer consumer migrations. Treat SBJLego and Jove’s Landing as references for a future application rewrite.

- Keep application AI instructions limited to conversational domain context. Describe command setpoints, observed feedback, connection state and current RFID observations through owning structural nomenclature; admission and actual device behavior remain host-owned. Avoid speculative corrective instructions that duplicate those contracts.

- IoTExplorer expects regular assistant use while the live facility host is active. Opt in to initial session prewarming at assistant initialization and retain the compatible session across turns. Domain guidance describes the subject matter in terms a model already understands, not the name or identity of the application. Preserve the framework’s cancellation, admission, and incompatible-session safeguards.

## Arduino / C++ conventions

The original IOT Arduino code and `Arduino/TrainStation/.clang-format` are the
local standard for embedded C++; the Swift tab-indentation convention does not
apply here.

- Use C++17, two-space indentation (no tabs), Allman braces for multi-line
  declarations, functions and control blocks, readable operator spacing, and
  `#pragma once` in headers. Small getters, trivial guards and enum values may
  remain on one line as in the original code. Prefer descriptive names,
  PascalCase types, camelCase operations, and underscore-prefixed private
  instance storage. Use constructor initializer lists (leading commas), typed
  enums, fixed-width integers, and bounded `std::array` values for embedded data.
- Keep reusable hardware adapters independent of station policy and BLE
  where practical. Use default traits and template composition for hardware
  choices, pin assignments, timing, thresholds, and transport endpoints.
  Put actual installation choices in `config.h`; keep `config_dft.h` compilable
  with conservative defaults. Use `PinIO<PINIO_DISABLED_PIN, GpioMode::...>`
  for absent or unverified hardware and `if constexpr` to omit all pin
  initialization/read/write and detection for disabled devices. Never treat
  a disabled pin's default return value as real feedback. Do not guess
  electrical wiring, threshold, polarity, or safe idle levels.
- Follow the existing lifecycle: construct objects without hardware I/O;
  initialize from `begin()` in setup; poll cooperatively via the scheduler and
  `TaskThunk`. Inject dependencies through traits or constructor arguments.
  Keep device recovery in the adapter that owns the hardware. Put inferred
  train presence and its timers in the station composition, not RFID, light
  or docking adapters. Distinguish unavailable input from measured clear
  and raw events from sustained levels.
- Prefer state changes and unsigned elapsed `millis()` arithmetic to absolute
  deadlines, sleeps or blocking loops. Use explicit debouncing/hysteresis
  for noisy inputs. Keep BLE callbacks bounded, defer persistent writes to
  the scheduler/main loop, validate exact wire lengths and ranges, report
  applied feedback rather than optimistic requests, and preserve deployed
  UUIDs, byte layouts, storage addresses, and hardware-tested behavior.
  Do not persist transient sensor events or tag history.
- Test pure algorithms with native C++ and integrated station behavior
  against deterministic peripheral doubles. Exercise disabled hardware,
  unknown/failure readings, timer rollover, concurrent events, noisy sensors,
  storage corruption and one-shot publication. For a refactor of a working
  station, compare identical input traces: GATT registration order, RFID
  poll/recovery timing, matrix callback and BLE bytes. Disabled hardware must
  produce no GPIO traffic. Do not add transport attributes merely to expose
  internal state. Build the real PlatformIO
  target and identify any physical verification still outstanding.
