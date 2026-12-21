# Vendor adapters

IoTVendors translates known device protocols into operations over the base transport. Facilities can combine the adapters into equipment without requiring a vendor protocol in application navigation or controls.

## Circuit Cubes

The vendor [Circuit Cubes protocol reference](Circuit%20Cubes.pdf) describes the UART commands, names, battery and output operations. The command and response characteristics carry multiple operations, not independent BLE registers. See [CircuitCube](../../Sources/IoTVendors/CircuitCube/CircuitCube.swift) for framing, timing, encoding and validation.

The rename adapter validates the name, submits one write, then uses bounded readback to determine the stored name. An uncertain write is never repeated automatically. Readback can establish the result even if acknowledgment failed; a mismatch preserves the observed value and diagnostic.

## Direct BLE and Arduino

[JoveRegister](../../Sources/IoTVendors/JoveBLE/JoveRegister.swift) retains independent reported state and write completions. The [Jove controls](../../Sources/IoTVendors/JoveBLE/JoveControls.swift) and [Arduino display](../../Sources/IoTVendors/Arduino/ArduinoDisplay.swift) own their address declarations, types and scaling. Only complete payloads update feedback. No register declaration authorizes a write. See [facility composition](../IoTFacilities/Facilities.md) for lifecycle and [presentation](../IoTFacilities/Presentation.md) for matrix editing and power controls.

## Power Functions

The [transmitter and client](../../Sources/IoTVendors/PowerFunctions) resolve a device's command route from exact tag identity and the application-supplied roster. RFID sightings and transmitter availability are independent. Submission does not establish a receiver's physical response. [Power Functions composition](../IoTFacilities/PowerFunctions.md) explains installation and wiring.

## ESP camera

[ESPCamera](../../Sources/IoTVendors/ESP/ESPCamera.swift) owns capture and light requests against a trusted origin. Discovery names cannot authenticate a device. Host applications choose trusted origins and configure local network permissions. A successful HTTP request is not a physical measurement; pending brightness requests can coalesce.
