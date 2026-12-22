# Transport verification

Automated tests mirror the runtime transport, addressing, serialization, discovery and property directories. The macro tests instantiate generated factories via the public module with a recording broadcaster. They verify independent device subscriptions, address/channel derivation and signed encoding.

The managed radio and UART fixtures exercise ordered connection attempts, readiness and failures, service identity, inventory replacement, notification interest and cancellation, admission, flow control, submission markers, completion ordering, bounded queues, dropped/replaced commands, timeouts and late replies. The RFID suites verify complete packets, repeat sampling and observer lifetime. HTTP tests check throttling and completion without actual network traffic. Property tests distinguish encoded request suppression from later feedback and reset.

## Hardware and service checks

- Discover, connect, read a standard battery characteristic, disconnect and reconnect. Test explicit UUID and composed service routes; check repeated UUID inventory and cached data without extra traffic.
- Cancel during connection and retry. Power off a connected device, toggle radio availability with scanning requested, and confirm recovery does not replay prior requests.
- With a controllable GATT peripheral exercise notification and indication activation, final cancellation, rejected reads, delayed acknowledgment, failed writes, flow control and service invalidation. Confirm only current-session data and confirmations are admitted.
- Exercise UART with a peer that sends unsolicited data before and after submission, delays feedback and fails acknowledgment. Verify independent devices do not block each other. Untagged late replies cannot be definitively correlated.
- Exercise Bonjour discovery, disappearance and rediscovery with a known service. Verify endpoint changes and discovery shutdown. Exercise HTTP against a controlled origin and check coalescing, final request and failures.
- Present valid, repeated and unknown RFID packets; verify sampling distinguishes reader changes, historical observations and a cleared detection.

Use the [transport architecture](Architecture.md) to interpret the ordering boundaries and [vendor tests](../IoTVendors/Testing.md) for hardware-specific protocols. The deterministic fixtures do not establish CoreBluetooth timing or physical delivery.


## Structural contracts

Transport regression coverage checks that the declared RFID size constraints agree with the binary codec, nested samples reject invalid counts and payloads on explicit validation, wire-address metadata matches the packed bytes, and state nomenclature agrees with existing presentation. Bluetooth inspection fixtures verify the decoded battery value and its range, ambiguity handling, exclusion of potentially identifying cache values, and equivalence of typed assigned numbers with their textual UUIDs. Custom UUIDs sharing a standard prefix must not be interpreted as standard values. Live metadata checks verify that comparison/content opt-outs leave invariant validation and existing control/feedback paths available. RFID content tests distinguish no-tag packets from valid nonzero identifiers. These are tests of the actual transport contracts, rather than copies of SBJStructure's generic annotation tests.

Live transport regression tests cover structural access to the shared application name, fresh default name instances, callback-independent equivalence, local and transformed control and feedback behavior, encoded deduplication, BLE serialization through the structural setter, canonical service identity, read-only discovery and cached inspection, and explicit connection command classification. Tests inspect scanner metadata without constructing a radio. The preview connection closure observes explicit connection commands without Bluetooth hardware.
