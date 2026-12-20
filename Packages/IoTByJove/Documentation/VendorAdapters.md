# Vendor adapters

Use IoTVendors with an existing device connection, or let IoTFacilities own the connection and subscriptions. [Explorer registration](../IoTExplorer/Shared/SampleCatalog.swift) selects the services and wiring.

## Circuit Cube characteristics

The bundled [APP COMMUNICATION COMMANDS R3](APP%20COMMUNICATION%20COMMANDS%20R3.pdf) describes commands for motor outputs, battery status, module names and current thresholds carried over the UART. The Cube adapter labels its existing transmit and receive characteristics as the command and response endpoints. These are shared protocol channels; battery, name and motor values are not separate BLE characteristics. The document describes the protocol, not additional discovered endpoints or permissions.

The rename sends the validated ASCII name with the bare naming prefix and CR/LF. It retains the first feedback packet for diagnosis and recognizes binary or ASCII status with optional line framing. A bounded 1-second submission interval precedes a 500-ms response window; name queries use the same timing. Only verified readback changes the cached API name to the requested value. The adapter never repeats an uncertain rename write automatically. A failed or absent acknowledgement is retained if readback cannot establish the requested name. The accepted response framing and timing still require physical validation; the documented wire command is unchanged.

## Direct BLE controllers

Use `.joveController(service)` for a motor and lights. Pass `motor: false, relay: true` for a lighting controller that also transmits PF commands. The optional transmitter is a route for separately configured PF equipment. Discovering the bridge gives no information about which receivers it controls.

| Register | Component / category / subcategory | Channel | Encoding |
| --- | --- | --- | --- |
| Motor power | 2 / 2 / 0 | control 1, feedback 2 | signed byte, scale 127 |
| Motor idle | 2 / 1 / 0 | shared 0 | unsigned byte, scale 127 |
| Light power | 3 / 2 / 0 | control 1, feedback 2 | unsigned byte, scale 255 |
| Light calibration | 3 / 1 / 0 | shared 0 | unsigned byte, scale 255 |
| Light sensor | 3 / 4 / 0 | feedback 2 | unsigned byte, scale 255 |
| PF relay | 5 / 2 / 0 | property 0 | PF command |
| R4 display | 7 / 2 / 0 | shared 0 | 12 bytes |

The adapters register characteristic nomenclature for their addressed control, feedback, calibration, sensor, relay and display registers when instantiated. [JoveRegister](../Sources/IoTVendors/JoveBLE/JoveRegister.swift) reads cached values and subscribes to updates. Only a complete payload changes the reported value. A command completion describes the BLE write. Feedback arrives independently. Repeated zero requests reach the transport. Disconnect requests a best-effort stop and invalidates the session. Check feedback before disconnecting when a confirmed stop matters.

Explorer enables direct power controls for unique writable characteristics. The controller applies its own calibration. Motor idle writes are available whenever its characteristic is writable, independently of motor power. Requested idle and device feedback remain distinct; lighting calibration retains explicit Apply. System All Off includes active direct outputs with a writable route. It never edits calibration or sends an arbitrary PF command.

## Arduino R4

Enable `hasDisplay: true` on an RFID station to share its BLE connection. For a standalone display use `ArduinoDisplay(device:)`. [ArduinoMatrixView](../Sources/IoTFacilities/Presentation/ArduinoMatrixView.swift) renders a value without any editing or device access. [ArduinoDisplayView](../Sources/IoTFacilities/Presentation/MatrixPanel.swift) presents the latest reported frame, with an explicit unknown state before feedback arrives.

[ArduinoMatrixEditor](../Sources/IoTFacilities/Presentation/ArduinoMatrixEditor.swift) edits a binding locally: draw or erase continuously, drag to shift horizontally and vertically, use directional shifts, reflect either axis, clear, fill, invert or randomize, and choose wraparound or blank fill. Watch and TV use individual pixel buttons and the same transformation controls. The editor can export the draft in C++, Swift or JSON on supported text/share platforms. `MatrixPanel` embeds the editor in its parent view. It follows reported feedback until the first edit, falling back to a blank working frame when feedback is unknown. Loading the reported frame discards the draft and resumes following feedback. Only Apply sends a frame, and a transport completion does not replace the reported value. Apply sends three little-endian words. Pixels run left to right from the top row, highest bit first within each word.

## ESP camera

Register only devices for which the app knows a trusted HTTP or HTTPS origin. Supply a host and optional port with no credentials, path, query or fragment. The resolver runs when creating the facility. Configure local network access, Bonjour services and HTTP permissions in the host app as appropriate.

```swift
let scanner = repository.addBonjour([
	.espCamera { device in trustedOrigins[device.name] }
])
```

Choose a unique lookup key for the deployment. Discovery names alone cannot authenticate a camera. The connection state describes the discovered route. Call `try await facility.camera.capture()` to request image bytes. Use `facility.light.request(50)` to request half brightness. HTTP success gives no physical reading. Pending light requests coalesce per camera at one-second intervals. Removing a facility disables new requests through its channel. Already submitted HTTP work may finish. The camera stays opt-in and outside Explorer’s BLE browser.
