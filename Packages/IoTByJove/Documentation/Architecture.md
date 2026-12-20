# Architecture

A controller asks for half power. With a signed scale of 127, that becomes 63 on the wire. The device can report a different value, report it later or remain silent. Keeping the request and the observation separate lets the caller decide what to display.

## From a request to a reading

1. [TransformedProperty](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift) stores the requested `control`. A transformer converts it to the device representation. An unchanged encoded command is suppressed.
2. [BLEProperty](../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift) packs the encoded value and sends it to the control address. Its feedback subscription can use a different address.
3. [BLEServiceIdentity](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift) resolves a composed address using the service namespace or accepts an explicit characteristic UUID. [BLEDevice](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift) submits the address to the connected peripheral session.
4. A cached or incoming payload can update `feedback` after decoding. The first accepted reading also seeds control if there is no encoded command. Later readings leave the requested control intact.

Characteristic nomenclature is descriptive metadata on the observable device, keyed by full service-qualified identity. Vendor adapters supply descriptions from their known protocol addresses; the inspector and detached report read the same resolved titles without affecting the routing or inventory.

A write response describes a transport operation. A device reading describes observed state. An application that needs proof of a physical outcome must decide which measurement establishes it.

## Ownership

| Area | Owns |
| --- | --- |
| Core | Scanner contracts, connection state, addresses, subscriptions, value transformations and binary packing |
| Devices/RFID | Reader detections, sampled observations and producer and consumer contracts |
| Transports/BLE | CoreBluetooth lifecycle, characteristic access, UART queue and the BLE RFID reader |
| Transports/Bonjour | Network service browsing, endpoint resolution and the visible device list |
| Transports/HTTP | Scheduling and coalescing URL requests |
| IoTFacilities subdirectories | Equipment composition and [vendor registrations](VendorAdapters.md), structural reports and reusable SwiftUI views |
| IoTFacilities | Typed factories, scanner reconciliation, observable facility entries and shared connection ownership |
| IoTVendors | Circuit Cube, Power Functions, Jove BLE, Arduino R4 and ESP camera protocols |

The shared scanner contract exposes a scanning switch and typed devices. Each implementation owns the lifetime of its results. Discovery does not imply a shared connection or command protocol. The host chooses devices, retains clients and subscriptions, supplies access configuration and decides when to issue commands.

## Package dependencies

The runtime targets use [SBJLocalization](../../SBJLocalization/README.md) for shared facilities such as symbols, observation, byte formatting, clamping and UUID conversion. The base target uses Swift Collections for the ordered UART queue. `IoTVendors` depends on `IoTByJove`. IoTFacilities builds on both targets and adds SBJStructure. SwiftPM resolves SBJStructure at package scope. IoTFacilities links SBJGauge; only IoT Explorer links SBJStructuredAI. See [Facilities](Facilities.md) for lifecycle and construction rules.

See [Public interfaces](PublicInterfaces.md) for usage, [API reference](APIReference.md) for declarations and [Future architecture](FutureArchitecture.md) for possible integrations.

## BLE concurrency

The discovery adapter, device state, subscription cancellation, write completions and UART responses share the main actor. Each BLEClient owns a serial executor for radio work. Retain actor isolation on callback types when implementing a custom transport. A callback can synchronously submit another command, cancel a subscription or disconnect. Complete state transitions before invoking client code.

The RFID producer replaces its silence deadline with each sample and cancels it on reset. Its timer uses a continuous clock and holds a weak reference to its owner.

## Compiler plugin

The base module declares [@DeviceProperty](DeviceProperty.md). SwiftPM builds IoTByJovePlugin for the compiler host using the same SwiftSyntax release as SBJStructure. The generated code uses ordinary BLEProperty initializers. Neither the app nor the vendor module imports the plugin.

## Connection reporting

[ConnectionState](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift) is the single observable connection status. The main actor begins an attempt with initiating. The managed driver reports establishing when connecting, discovering when requesting services and configuring when requesting characteristics. Consumers can skip intermediate observations. Progress is descriptive and never gates communication. Characteristic discovery still determines readiness. Notification activation, descriptor discovery and individual I/O failures do not add handshake requirements.

[BLEConnectionLifecycle](../Sources/IoTByJove/Transports/BLE/Boundary/BLEConnectionLifecycle.swift) retains the first discovery failure through the cancellation needed to release the peripheral. An intentional cancellation is a normal disconnection. A disconnect after readiness without a system error is still a loss if the caller did not request it. Radio unavailability and denied access are reported for affected connection attempts. Scanning alone does not create a device connection state. Deadline policy, retries and command replay are unchanged.

## Internal BLE command and event boundary

[BLECentralPort](../Sources/IoTByJove/Transports/BLE/Boundary/BLECentral.swift) creates an independent actor for each BLEClient. It constructs [BLERadio](../Sources/IoTByJove/Transports/BLE/Boundary/BLERadio.swift) on the actor’s serial Dispatch queue and supplies that queue to CBCentralManager. [BLEPeripheralSession](../Sources/IoTByJove/Transports/BLE/Boundary/BLEPeripheralSession.swift) handles one connection attempt, including service discovery, notifications, write readiness and acknowledgements. Each delegate checks its queue before accessing radio state.

The actor and delegates share a queue. Delegates never call actor-isolated methods directly. They submit [immutable events](../Sources/IoTByJove/Transports/BLE/Boundary/BLEMessages.swift) through the same FIFO as commands. The actor validates scan and session IDs and executes accepted radio commands synchronously between suspensions. The test port can expose those commands to a recorder instead.

[BLEDiscovery](../Sources/IoTByJove/Transports/BLE/Boundary/BLEDiscovery.swift) consumes results on the main actor. Stopping a scan discards pending publications and retains known devices. CoreBluetooth supplies no scan generation for an advertisement already in flight. The radio labels it with the generation active at delegate delivery.

The device installs its existing notification routes before publishing connected state. Reads use the latest delivered value. A disconnect invalidates the session, clears cached readings and completes unresolved writes. A completion reporting a lost acknowledgement cannot establish physical delivery. A subsequent connection uses a fresh session identifier.

BLEClient uses one radio execution path. BLEDevice manages one peripheral across connection attempts. It owns subscription intentions, latest readings, observable metadata and pending consumer callbacks keyed by value identifiers. BLEPeripheralSession owns the live CoreBluetooth objects, discovery and write flow control for a single attempt. The main actor retains observable state and application closures. A stalled main actor delays publication and completion delivery. The managed radio can continue processing UART replies and deadlines. Streams preserve repeated readings and have no fixed capacity, so sustained traffic can grow memory use.

Finishing a port drains admitted inputs, requests radio cleanup and releases the driver on the executor. This does not wait for the hardware to confirm disconnection.

## UART request lifecycle

[BLEUART](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift) owns the main-actor subscription and callbacks. [BLEUARTLane](../Sources/IoTByJove/Transports/BLE/UART/BLEUARTLane.swift) holds one active request and up to 64 waiting requests per session and feedback address. Callers sharing the same reply channel share ordering. A drop key replaces only the same caller’s waiting request, in place. The queue limit applies after replacement. The input and result streams remain unbounded.

BLECentral advances one synchronous transition per input. A transition can start one write. A sleeping timer submits a tokenized event through the same input stream. No transition waits for the radio, a response closure or a deadline. A write-only request finishes on its own transport send or acknowledgement. Requests expecting feedback ignore successful transport completions. By default they retain the original deadline; an async exchange can opt into a separate bounded submission interval and a full response window beginning at submission. The default accepts any nonempty reply. An optional vendor predicate can skip unrelated packets without extending the deadline. The central retires the write identifier with its request so a later transport callback cannot release a successor. A failed write releases the slot. Session termination or invalidation settles outstanding calls.

The managed lane waits for subscription activation before issuing a feedback-dependent write. The default active request deadline includes activation and flow control. An exchange with a separate submission interval can distinguish expiry before the submission marker from a missing response after that marker. Write-only requests preserve FIFO order and do not require activation. The radio marks submission on the ordered input immediately after handing the payload to CoreBluetooth. Until that marker, incoming values reach normal observers but cannot complete the active request. A reply after submission can precede acknowledgement. Custom broadcasters use entry into their send method as the observable submission boundary.

Direct writes with response use a separate 30-second deadline. Expiry settles the caller once. The peripheral keeps the original acknowledgement slot until a matching FIFO callback or session cleanup. A delayed callback consumes that slot and cannot settle the next caller. The transport cannot determine whether an unacknowledged write took effect. A permanently missing callback leaves the FIFO position unresolved until invalidation or disconnect.

Cancellation of a waiting request removes it. Active cancellation, detachment or timeout withdraws a write still held for flow control and opens a drain interval. One late response is discarded or the interval expires after the shorter of the request timeout and 100 ms. Old timer tokens cannot affect a successor. Commands already passed to CoreBluetooth cannot be recalled. A later untagged response can still be mistaken for the next request. Protocol-level identifiers would be required for definitive correlation.

A custom BLECharacteristicAccess has no managed session. Its adapter uses a local central port for the same scheduler and invokes the custom broadcaster on the main actor. It cannot make a custom broadcaster independent of main-actor stalls.

### BLE name updates

The managed radio snapshots the advertised local name and CoreBluetooth name separately. A service match within the active scan allows a later name-only report for the same UUID. The client updates its existing object and re-sorts when its display name changes. UUID breaks ties. Scan filtering and duplicate-delivery settings are unchanged.

On connection the radio samples the peripheral name again. Delegate name updates pass through the central with the connection attempt identifier. The observable device accepts them only for its current open attempt. Name changes never delay readiness or start a UART transaction.

### Characteristic identity and inventory

The radio expands short UUIDs with the Bluetooth base UUID for matching. Within a session a characteristic sharing the service namespace has an unambiguous four-byte route. Other UUIDs keep all sixteen bytes. The same composed and explicit UUIDs reach the same route. The radio retains CoreBluetooth objects on its executor.

Discovery sends an immutable inventory with the ready event. BLEDevice retains the internal observable snapshot until invalidation or disconnect. Entries preserve discovery order and all declared capability bits. A repeated UUID appears once per instance in the snapshot. UUID routing still selects the last matching instance. Individual duplicate instances cannot be selected by clients.

Composed services retain the existing namespace readiness requirement and descriptor discovery scope. Services declared by explicit UUID accept any nonempty characteristic inventory. Register one declaration per service UUID. The first match supplies the client’s label and addressing convention. Each session still selects one service. BLEDevice checks read access against the snapshot. BLEPeripheralSession resolves the preferred write mode against the live characteristic. Under backpressure each address retains its newest unsent write. A newer acknowledged-mode write also supersedes a blocked write. Submitted writes awaiting acknowledgement retain their FIFO positions.

## Notification lifecycle

BLEDevice groups listeners by characteristic on the main actor. It submits the aggregate initial read policy when demand changes and restores each retained address once on reconnect. The peripheral session serializes enable and disable requests for characteristics supporting notifications or indications. A change of interest during a transition waits for the delegate callback. The session then reconciles confirmed hardware state with the latest demand. Failures are observable without an automatic retry loop.

Managed UART suppresses the initial read because read results and incoming messages share the same value callback. BLEProperty retains the initial read when the characteristic is readable and empty. A read that was already submitted cannot be withdrawn. Connection readiness remains independent of notification confirmation.

## Service changes on a live link

Each peripheral session tracks its selected service by object identity. Invalidating another instance with the same UUID leaves this session alone. Losing the selected service retires its characteristics, pending confirmations and notification state. If characteristic discovery was still in progress, the driver restarts service discovery directly. Callbacks from retired characteristics and services cannot populate the new inventory.

For a ready session, the central stops admitting operations and closes its UART lanes. The device clears cached readings and notification states, enters discovery and submits rediscovery through the same command stream. This orders outstanding commands from the old inventory ahead of rediscovery. The central settles pending direct writes once and ignores late completions. The driver discovers the selected service on the existing link. The normal ready path replaces the inventory and restores current subscriptions. A disconnect during recovery takes precedence. A discovery failure follows the existing teardown path with its original progress and diagnostic.

### Name ownership

The core DeviceNames observable identity distinguishes Hardware, Advertised, API and Reported sources. The transport or device creates it once, using the initial BLE hardware observation or a registered hardware description. Hardware is immutable. Discovery updates advertising, vendor adapters bind optional read/write closures, and apps own reported labels and persistence. Facilities forward the same identity and derive the display name without recomposing snapshots. Detached reports copy only the strings, not the operations.
