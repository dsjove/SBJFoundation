# Vendor adapters

IoTVendors translates known device protocols into operations over the base transport. Facilities can combine the adapters into equipment without requiring a vendor protocol in application navigation or controls.

Vendor values and live adapters use SBJStructure and SBJLocalization. Structural metadata describes the wire values, nested components, command effects and observations; inspection never grants command authority. The vendor constructor and codec remain the authority for protocol behavior. In particular, structural validation of a Power Functions command's receiver channel is explicit and does not rewrite the binary codec. A live register's reported value is read-only, with feedback provenance unavailable until a complete payload is decoded. Register writes continue through the explicit send/completion path, rather than an assignment to reported feedback.

The Arduino matrix is a local structured draft; its fill, flip and scroll operations mutate only the value. The matrix also exports and imports whole-frame ASCII art, using one character for each pixel in display order. Export defaults to "#" for on and "." for off; callers can choose distinct characters. Import validates the complete frame dimensions and accepts at most two distinct pixel characters. It prefers the supplied on character (by default "#"); when absent, it prefers ".", space, or "0" as background, otherwise the first encountered character becomes on. A single unknown symbol therefore denotes a lit frame. Spaces are preserved as pixels and a single final line ending is accepted. The display transmits on explicit animated request or opt-in live request using the direct endpoint and bounded coalescing. See [presentation](../IoTFacilities/Presentation.md) for the difference between an editable draft and a live device command.

Live resource owners opt out of structural equivalence and document-content classification where appropriate; registers, display frames and Jove component feedback can have content independently of ownership. Wire commands, matrix drafts and typed enumerations retain structural comparison and normal content semantics. A zero-power command or fully dark frame is meaningful. See [structural modeling](../StructuralModeling.md). Static nomenclature follows the automatic declaration and case conventions; shared descriptions are reused rather than duplicated across control and presentation. Arbitrary application implementations of PFMeta remain caller-owned; the receiver exposes its channel, mode, presence timeout and latest sighting, not the tag or entire metadata record.

## Circuit Cubes

The vendor [Circuit Cubes protocol reference](Circuit%20Cubes.pdf) describes the UART commands, names, battery and output operations. The command and response characteristics carry multiple operations, not independent BLE registers. See [CircuitCube](../../Sources/IoTVendors/CircuitCube/CircuitCube.swift) for framing, timing, encoding and validation.

Cube power requests always use the existing feedback response window, not a selectable delivery strategy. No launch argument alters transport behavior. The rename adapter validates the name, submits one write, then uses bounded readback to determine the stored name. An uncertain write is never repeated automatically. Readback can establish the result even if acknowledgment failed; a mismatch preserves the observed value and diagnostic.

## Direct BLE and Arduino

[JoveRegister](../../Sources/IoTVendors/JoveBLE/JoveRegister.swift) retains independent reported state and write completions. The [Jove controls](../../Sources/IoTVendors/JoveBLE/JoveControls.swift) and [Arduino display](../../Sources/IoTVendors/Arduino/ArduinoDisplay.swift) own their address declarations, types and scaling. Only complete payloads update feedback. The Arduino matrix also declares a strict lossless string scalar literal, separate from the permissive ASCII-art import and the hardware wire codec. Display’s property overlay reads reported feedback and assigns a complete typed frame through its shared request path; prospective admission requires the current register endpoint to be writable. No register declaration authorizes a write. See [facility composition](../IoTFacilities/Facilities.md) for lifecycle and [presentation](../IoTFacilities/Presentation.md) for matrix editing and power controls.

## Power Functions

The [transmitter and client](../../Sources/IoTVendors/PowerFunctions) resolve a device's command route from exact tag identity and the application-supplied roster. RFID sightings and transmitter availability are independent. Submission does not establish a receiver's physical response. [Power Functions composition](../IoTFacilities/PowerFunctions.md) explains installation and wiring.

## ESP camera

[ESPCamera](../../Sources/IoTVendors/ESP/ESPCamera.swift) owns capture and light requests against a trusted origin. Discovery names cannot authenticate a device. Host applications choose trusted origins and configure local network permissions. A successful HTTP request is not a physical measurement; pending brightness requests can coalesce.


A BLE Power Functions transmitter can receive a route-availability predicate from its owner. An unavailable route reports disconnected and does not submit a command; the scope of a facility session uses this to retire retained transmitters across connection generations. Standalone transmitters without a predicate continue to use the peripheral connection state.

[ArduinoRFIDReader](../../Sources/IoTVendors/Arduino/ArduinoRFIDReader.swift)
groups the generic RFID producer (with its host silence timer disabled) and
the per-reader timeout register. It submits only explicit authorized changes
with response; the setting is observed from firmware feedback instead of
being inferred from delivery. The Arduino firmware publishes empty RFID
feedback on absence timeout, independently of the Apple connection. The default
is 60 seconds; station docking (Passive or Charging) holds expiry and departure
restarts the absence timer. Legacy producers
may continue to use their host-side deadlines.

The [station firmware protocol](../Arduino/Station.md) defines the reader
timeout, direct matrix requests and full app-owned RFID snapshot registration
with persistent storage verification.
