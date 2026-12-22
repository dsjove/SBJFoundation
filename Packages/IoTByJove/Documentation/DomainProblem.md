# IoTByJove — domain problems

## A hardware partnership should not make every application team a transport specialist

Imagine the company investigates an optional physical display for character statistics. The hardware partner provides a protocol, one team prototypes the device, and another adapts a different vendor for a related product. If each feature owns scanning, subscriptions, binary encoding, feedback, queues and timeouts, the company has several implementations of infrastructure that should behave consistently. A disconnected-device bug can be fixed in the prototype and remain in the shipped product; QA has to rediscover the same lifecycle hazards in each adapter.

IoTByJove separates reusable transport, discovery, observation and property contracts from vendor-specific interpretation. The IoTVendors module can adapt Circuit Cube or Power Functions without making every client learn its rules. @DeviceProperty reduces repeated address and property factory declarations. A shared boundary for control requests, feedback, subscriptions and codecs lets the platform team correct common mechanics while vendor specialists own protocol behavior. Discovery over BLE or Bonjour does not mean a device is ready or that both use the same command protocol.

## When one accessory serves two screens

A physical character display can have separate panels for health and stamina. Each team wants an independent entry in its list. Closing the stamina panel should leave health updates running. The [facility repository](IoTFacilities/Facilities.md) lets the app build both entries together, share one connection and preserve their readings across list updates. The application supplies the panel identities and decides which services represent each product.

## Give QA and support a common account of what happened

A UI reporting a requested value as observed state can mislead both QA and users. An acknowledgement is not proof of physical effect, and an optional display failure must not silently overwrite the authoritative character data. The shared connection lifecycle and UART scheduler centralize disconnect cleanup, queued request handling, deadlines and late completion behavior. Old sessions cannot supply authoritative new-session readings; a lost acknowledgement can leave delivery uncertain. UART serializes requests; HTTP coalescing is appropriate only when replacing pending work is intended. RFID sampling addresses another shared transport-adjacent responsibility. Untagged late replies remain a protocol limitation, not a guarantee a scheduler can provide.

When the company ships several integrations, their controls should consistently distinguish a requested state from observed feedback and report uncertainty honestly, even though each vendor’s protocol and capabilities differ. The host owns device selection, access policy and the consequences of physical commands. The optional IoTAI integration exposes the actual installation through shared structural semantics rather than introducing a second domain representation. Physical commands remain host operations; they cannot become reversible through a structural transaction. For one simple peripheral, a direct adapter may be cheaper. For several integrations, compare how many teams must patch a disconnect or timeout defect. Use deterministic lifecycle, cancellation, replacement and encoding tests, then verify real hardware separately. The optional display is simply a way to illustrate the company's development cost; no character application needs hardware to justify the rest of the foundation.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.

## Presenting unfamiliar devices

A registered service can be useful before anyone writes a vendor adapter. A technician can identify the available characteristics, inspect cached bytes and read standard values. A model number does not authorize a motor command. The same app can add a control panel for recognized equipment while keeping the rest of the devices available for inspection. Structural declarations and cached diagnostic reports preserve that distinction for consumers.
