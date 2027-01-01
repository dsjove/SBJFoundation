# Public interfaces

Use `IoTByJove` for device communication. Add `IoTVendors` when the device follows a supported vendor protocol. The [IoT Explorer](../../IoTExplorer/Presentation/ContentView.swift) shows a complete SwiftUI browser.

## Discover and select a device

Keep the scanner on the main actor. `DeviceScanning` exposes the scanning switch. `DeviceScanner` adds the typed list of devices. Each `DeviceIdentifiable` has a UUID, whose lifetime depends on the provider.

| Client | What appears in `devices` | When scanning stops |
| --- | --- | --- |
| `BLEClient` | Peripherals advertising a configured service, keyed by peripheral identifier | Known devices remain. `removeDevice(_:)` disconnects and removes a selection. |
| `MDNSClient` | Visible Bonjour services with network endpoints | Browsers and resolution connections are cancelled and the list clears. Rediscovery can produce a new UUID. |
| `PFClient` in `IoTVendors` | Nonzero RFID observations resolved by a caller-supplied metadata lookup | New detections are ignored. The periodic timeout check still applies. |

For BLE, retain the client for the lifetime of its devices and call `connect()` on the selected `BLEDevice`. Observe `connectionState`. Removing a managed device detaches it. Use the newly discovered instance to reconnect after removal. An advertisement alone gives no access to a characteristic. For Bonjour, pass service types to `MDNSClient(services:)` and use the resulting endpoint with the application’s network protocol.

### BLE peripheral ownership

Use `BLEClient(services:)` to discover devices and retain the client while using them. Connect and disconnect through the selected `BLEDevice`. Observe its state and use its characteristic access methods. The radio and session delegates run on the dedicated executor.

The client does not adopt external CoreBluetooth peripherals.

For a complete scanner restart, first finish any vendor-specific equipment stop sequence, then call `await client.shutdown()`. This terminal operation clears discovery, disconnects and detaches retained handles, and waits for the transport to close. Create a new client to scan again; the old client cannot resume scanning. It does not reset peripheral firmware or the operating system’s Bluetooth cache.

For hardware-independent previews, use `BLEDevice(preview:)` or the initializer with `makeConnection`. After calling `connect()`, a preview driver can call `updatePreviewConnection(.connected)` or supply a failure in `.disconnected(...)`. After requesting disconnect, report `.disconnected()`. A preview cannot transmit data. Devices from a BLEClient ignore preview updates, including after removal.

### BLE identifiers

`BLEServiceIdentity(name:)` uses the same value for the label and the namespace. It keeps the first twelve UTF-8 bytes, padding shorter values with zeros. This preserves deployed ASCII identifiers. Different labels can produce identical bytes. Use a fixed identifier and a separate label when localizing.

```swift
let service = BLEServiceIdentity(name: "Jove Express")
let control = service.characteristic(for: service.baseAddress.apply(channel: PropertyChannel.control))
let labeled = BLEServiceIdentity(identifier: service.identifier, name: "Express")
```

For existing composed declarations the address parameter and property are now `baseAddress`. The three-argument initializer still accepts a twelve-byte namespace as Data. Use `service.characteristic(for: address)` to resolve the full identity. Its `identifier` supplies the characteristic CBUUID. The original DeviceAddress access methods remain available.

```swift
let battery = BLEServiceIdentity(standard: .battery)
let level = battery.characteristic(.batteryLevel)
// On a connected BLEDevice discovered for this service
device.request(value: level)
```

Use [BLEStandardService and BLEStandardCharacteristic](../../Sources/IoTByJove/Transports/BLE/Identity/BLEAssignedNumbers.swift) for the subset of [Bluetooth SIG Assigned Numbers](https://www.bluetooth.com/specifications/assigned-numbers/) recognized by the transport. Recognition requires the Bluetooth base namespace, not just a matching UUID prefix. Other standard or vendor-specific UUIDs remain valid identities but are not interpreted as a known characteristic.

String initializers accept four or eight hexadecimal digits or a hyphenated 128-bit UUID. Invalid strings return nil. CBUUID overloads accept identifiers directly. Service equality and hashing use the expanded Bluetooth UUID. A characteristic identity includes both UUIDs. The same UUID in a different service is a distinct endpoint.

BLEDevice accepts resolved identities for send, cached read, request and sink. For another service, writes complete as `.notSent(.characteristicUnavailable)`, cached reads return nil, requests return `.characteristicUnavailable` and subscriptions are inert. The existing BLECharacteristicAccess contract and UART APIs retain their DeviceAddress inputs.

### Characteristic nomenclature

Vendor adapters can attach display-only `SBJNomenclature` to a service-qualified characteristic identity or a composed address on `BLEDevice`. The metadata exists independently of the live inventory and survives a disconnect/reconnect of the same device instance. It does not create a characteristic, issue a read, subscribe or change access capabilities.

```swift
device.registerCharacteristicNomenclature(
	.init(title: "Sensor reading", summary: "Raw measurement from the device."),
	for: identity
)
```

An application can register its own description first, or pass `replaceExisting: true` to deliberately override a default. A foreign service identity is ignored. The inspector and detached report use the registered nonempty title, then the known Bluetooth assigned name, then the UUID. The local inspector also shows the registered summary and retains the original identifier and raw bytes.

### Connection state

A switch can ignore the associated values or use them to display progress and explain a failure.

```swift
switch device.connectionState {
case .connecting(let progress):
	print(progress)
case .connected:
	print("Connected")
case .disconnected(let failure):
	if let failure { print(failure.localizedDescription) }
}
```

Use `device.connectionState.presentedValue` for the current label. A normal disconnect and the initial state carry nil. A failed attempt and an unexpected loss carry a `ConnectionError`. The reason is transport-independent. Progress identifies the last preparation step when applicable. Optional domain, code and diagnostic text are copied from the underlying error. Avoid displaying diagnostic text as a localized user message.

Use `if case .connecting = state` or `state.isDisconnected` to match all associated values. Equality compares the entire payload. A retry replaces the previous failure. Store a separate phase label if a consumer needs a stable string.


## Bind a control to feedback

For a peripheral with separate control and feedback channels, supply the address defined by its firmware. This example assumes signed one-byte levels and a neutral reset value.

```swift
import IoTByJove

@MainActor
func makeLevel(
	device: BLEDevice,
	address: DeviceAddress
) -> BLEProperty<ScaledTransformer<Int8>> {
	BLEProperty(
		broadcaster: device,
		controlChar: address.apply(channel: PropertyChannel.control),
		feedbackChar: address.apply(channel: PropertyChannel.feedback),
		transformer: ScaledTransformer<Int8>(127),
		defaultValue: 0
	)
}
```

Keep the property alive while observing `feedback`. Assign `control` to request a change. Two values that encode to the same integer can produce one write. Feedback can remain at its default until a valid payload arrives. Calling `reset()` assigns the default through the control setter and can send a command. Use it only when that behavior is intended.

Use `IdentityTransformer` for equal representations, `LocalControlledProperty` for immediate local feedback or `TransformedProperty` to supply a custom send closure. A closure can return immediate feedback or return `nil` and deliver it later through `receiveFeedback(encodedValue:)`.

## Read bytes and observe updates

`BLECharacteristicAccess.cachedValue(for:)` returns the cached payload when available. `request(value:)` returns `.queued` when the radio accepts the command, or `.disconnected`, `.characteristicUnavailable`, `.unsupported` or `.rejected`. A queued request can still fail before a reading arrives. To request a fresh reading, install a sink first and retain the returned `DeviceSubscription`.

```swift
import Foundation
import IoTByJove

@MainActor
func requestReading(
	from device: BLEDevice,
	at address: DeviceAddress,
	receive: @escaping @MainActor (Data) -> Void
) -> DeviceSubscription {
	let token = device.sink(id: UUID(), to: address, with: receive)
	device.request(value: address)
	return token
}
```

Retain the subscription token for as long as you want updates. Cancelling or releasing it removes only that registration. On `BLEDevice`, the same observer ID can listen on multiple characteristics. Reusing an ID on the same characteristic replaces its handler. Releasing the old token leaves the replacement intact.

The first listener requests updates when connected. The last cancellation requests deactivation. Observe `device.notificationState(for: address)` for `.inactive`, `.enabling`, `.active`, `.disabling` or `.failed(reason)`. A failure can identify a missing characteristic, unsupported updates, command rejection, unexpected state or a transport error with domain and code. Explicit reads still deliver to registered handlers when updates are unsupported. To retry after a failure, disconnect and reconnect with the tokens retained, or remove all listeners and subscribe again.

By default, activation reads an empty readable characteristic once. Use `device.sink(id: id, to: address, initialRead: .never, with: receive)` for protocol messages. Any listener requesting `.never` suppresses that read at activation. Explicit reads remain available.

Writes default to `.withoutResponse`. Pass `mode: .withResponse` to prefer acknowledgement. When only one mode is available the radio uses it. UART prefers acknowledgement. Supplying a completion leaves the preference unchanged.

The completion receives `.sentOnly` after local submission without response, `.responseReceived` after acknowledgement, or `.error` on a transport error. A `.notSent` result carries `.disconnected`, `.characteristicUnavailable`, `.unsupported`, `.payloadTooLarge(actual:maximum:)`, `.replaced` or `.rejected`. Disconnection or invalidation while awaiting acknowledgement leaves physical delivery uncertain. An acknowledgement alone cannot establish a motor’s speed.

A direct confirmed write that receives no acknowledgement within 30 seconds of submission returns `.error(BLEWriteError.acknowledgementTimedOut)`. Delivery is uncertain. Check hardware state before retrying. The radio checks the payload against the maximum for the effective write mode before replacing a waiting command. Vendor adapters own fragmentation.

Observe `valueFailure(for:)` on BLEDevice alongside `cachedValue(for:)`. A failed update leaves the last successful bytes available. A successful update clears the failure. The callback can represent an explicit read or a notification, so the failure describes the characteristic. Notification activation is tracked separately.

## Radio availability

Use `client.scanning` to request or pause discovery. Observe `client.radioState` for `.initializing`, `.resetting`, `.unsupported`, `.permissionDenied`, `.poweredOff`, `.ready` or `.scanning`. Its `presentedValue` provides the status text used by IoTExplorer. A scan request survives temporary loss of radio availability.

## Choose a communication pattern

- **Binary messages.** `IoTPackable` appends to a buffer with `pack(into:)`. `IoTUnpackable` reads successive fields using a cursor. Integer fields are little-endian. `CountedBytes` prefixes a payload of up to the one-byte length limit with its length. A failed field can advance the cursor, so save the starting offset if a parser needs rollback.
- **Serial requests.** Call `BLEUART.connect()` and wait for the device to be connected before submitting work. Each feedback channel admits one active request and a bounded waiting queue. A matching `dropKey` replaces a waiting request from the same caller. Writes and responses are asynchronous. A timeout, cancellation, failed write, replacement, full queue or disconnect returns `nil` through the existing optional API. Cancelling an async call cannot undo a command already transmitted. Allow for a bounded additional delay after a timeout or active cancellation while the channel drains a late reply.
- **HTTP controls.** `HTTPRequestThrottler` keeps the newest pending request and reports superseded requests as dropped. Use separate throttlers for independent streams. Avoid coalescing when each command must arrive.
- **RFID.** `BLERFIDProducer` samples `RFIDDetection` values. Repeated IDs increment the sample count. Elapsed reader time must exceed the noise threshold to mark another round. An empty or all-zero ID clears the detection. Positive host silence timeouts also clear stale state. Set the host silence timeout to zero for a reader that reports its own expiry through an empty UID.

## Shared wording and accessibility

[IoTNomenclature](../../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift) supplies stable keys for discovery actions, connection state, control, feedback and RFID measurements. `ConnectionState.nomenclature` names the field. Use an instance’s `stateNomenclature` for its symbol and label, `presentedValue` for display and `accessibilityValue` for the current spoken value. Both RFID observation types supply default type nomenclature. Keep reader identifiers and current readings in the runtime value. Static property and case descriptors use the macro-discovered `propertyNameNomenclature` and `caseNameNomenclature` conventions; where the Swift name conveys the meaning, derive the title with `#SBJAutoNomenclature` or rely on the generated fallback. Type-level nomenclature is inherited automatically unless a field has distinct contextual meaning. Runtime enum presentations reuse the generated case lookup except where an associated payload supplies the actual presentation.

For a connection in progress, use `progress.presentedValue`. For a failure, `failure.presentedValue`, its reason and the disconnected state share the same wording. Read `failure.progress` separately when the phase matters. Underlying diagnostics remain available for troubleshooting.

`BLEWriteResult.valueNomenclature` distinguishes a write that was never sent, a send without confirmation, a response and an error. A response alone cannot establish the physical result. `BLEServiceIdentity.presentedValue` uses the service name.

An app using SBJHelp can register the set alongside its own vocabulary. The application owns the help resource and presentation.

```swift
import IoTByJove
import SBJHelp

var configuration = SBJHelpConfiguration.standard
configuration.addNomenclatureSet(IoTNomenclature.self)
```

For example, the HTML token `NOM_iot.feedback\` uses the same entry as `IoTNomenclature.iotFeedback`. See [help configuration](../../../SBJHelp/Documentation/PublicInterfaces.md).

### UART exchange outcomes

Use `uart.exchange` for a single awaited outcome or `uart.submit` for immediate submission with an optional main-actor completion. Existing `call` overloads still deliver optional data. All three entry points share ordering, replacement, cancellation and capacity rules.

| Expectation | Completion |
|---|---|
| `.feedback` | First nonempty packet after submission, the compatibility default |
| `.matching(predicate)` | First nonempty packet after submission accepted by a short synchronous Sendable predicate on the BLE central |
| `.writeOnly` | Matching transport completion, either `.sent` or `.acknowledged`. Neither establishes physical output. |

`BLEUARTOutcome.response` carries the reply bytes. Other outcomes distinguish invalid input, unavailability, replacement, overload, cancellation, disconnection, timeout and write failure. Switch on `.writeFailed(let failure)` to distinguish a local refusal, write transport error, notification failure or feedback delivery failure. Transport errors preserve domain and code. The optional convenience API still returns nil on failure. Filters cannot distinguish two valid-looking replies without transaction identifiers.

### Device names and identity

Use the UUID for identity. Names may change or be shared by multiple devices. `DeviceNames` is one main-actor observable identity, shared by transport, vendor and facility layers.

| Name | Owner | Behavior |
| --- | --- | --- |
| Hardware | Transport or vendor descriptor | Immutable at construction; initial BLE peripheral name when available, otherwise a configured hardware description (e.g. Circuit Cube, Power Functions or ESP Camera). |
| Advertised | Transport | Read-only to consumers; discovery updates the BLE local advertising name or Bonjour service instance name. |
| API | Vendor | Last successfully decoded vendor name. Optional read and write closures supplied by the vendor; capabilities derive from closure presence. |
| Reported | Application | Optional label; no hardware write. Assign nil or an empty label to clear it. |

The computed `displayName` selects Reported → API → Advertised → Hardware → construction-time fallback. `DeviceIdentifiable.names` is the shared device contract. Its immutable reference is nonisolated, while mutable name state and vendor operations remain main-actor isolated. `BLEDevice.names`, `MDNSDevice.names`, and `PFDevice.names` own a single identity, and vendor adapters bind their optional asynchronous read and write closures on it. `Facility.names` forwards that same instance; `Facility.name` is a convenience accessor. The legacy transport `name` setter remains an application-label setter.

A verified write updates only API; a mismatched verification records the actual decoded name. A failed read or unconfirmed write preserves the last known API value. Rebinding operations invalidates stale completions without clearing the cached name. Hardware stays fixed even if BLE reports a different peripheral name later; the latest raw peripheral name remains separately available. `FacilityRegistration.hardwareName` supplies a known hardware default at discovery without requiring vendor knowledge in the transport.

Assign `names.reported` to edit an application label. Explorer stores labels locally by peripheral UUID and never sends them to hardware. Other applications own their own persistence. The right-hand inspector and detached system report expose all four fields. Name fields in detached reports grant no command authority.

Discovery and reported label names are trimmed at their source boundary; missing or blank transport observations leave the last usable observation intact. Nonblank API names preserve the exact vendor-decoded value. A missing API name remains nil until a successful read or verification; an unsupported API never populates that field.


## Live structural access

Import SBJStructure alongside IoTByJove to inspect a model's properties and method definitions. Access is main-actor isolated for live transport objects. For example, `DeviceNames.propertyMetadata(for: \DeviceNames.reported)` identifies the writable application label. `BLEDevice.propertyMetadata(for: \BLEDevice.discoveredCharacteristics)` identifies the read-only cached characteristic inventory. The metadata references the existing objects and invokes their ordinary accessors; it does not create a separate transport or grant permission to execute hardware commands.
