# Explorer semantic exposure

The actual configuration, typed facility groups and live components form the information source. No detached AI model, custom tools or Explorer test target is introduced.

- Facility names and group nomenclature support discovery independently of selection or connection. Connected reads the observed connection state and writes through the facility host's existing connection/disconnection lifecycle. Raw BLE connect is not an alternative host operation.
- The installed Cube has one logical Motor (port A) and Lights (ports B and C). The logical names identify outputs; port labels and Motor role / Lighting role are descriptive wiring and classification. The motor remains Double in percent, from -100 to 100; lighting is 0 to 100.
- A PowerChannel property overlay presents a single projected value for the owner, reading optional feedback and writing through control. Its children remain inspectable. Requested power is not a measurement. The Cube has no measured power provider.
- SBJStructure owns traversal. Explorer selects sibling-first through SBJAIConfiguration, and the semantic resolver prefers full supplied-key matches to partial matches. Shared tools follow model capability, scope and host authority. The app does not hard-code tool names or register device-specific tools.
- The host uses prospectiveAutomatic. The owner checks value constraints and current admission before a setter runs. Valid assignments execute directly without a human review step. Requests do not guarantee a physical result.

The vendor uses its field-tested feedback-paced UART exchange. No production launch-argument experiment changes delivery behavior or logs raw device data. The generic transport retains write-only support for other protocols.

See [assistant integration](AI.md), [structural modeling](../StructuralModeling.md), and [Explorer acceptance](../IoTExplorer/Testing.md). Measure native completion separately from deterministic validation and dispatch, and verify equipment behavior on the deployed hardware.

## Generate a station display pattern

The Display owner exposes a whole-frame property overlay, reading the last reported frame and writing the typed ArduinoR4Matrix through the live prospective assignment contract. The matrix adopts the shared lossless string scalar contract; the exact literal grammar is disclosed on demand through the existing resolve or describe tool. Its 12 by 8 binary image remains a Swift value, not a collection of AI-controlled pixels or a vendor-specific tool. See [vendor adapters](../IoTVendors/VendorAdapters.md).

For a request to draw a train on the station display, the model resolves the display’s intended exact address, synthesizes the image according to the declared grammar and submits one generic write. A known writable address and format do not require a read of feedback. Ambiguous targets still need clarification. Existing host authority, revision and owner availability checks govern the request. The setter delegates to the same register send used by the manual editor; the device feedback remains separate from the requested frame and transmission result.

Test whole-frame conversion, invalid literals, rejection without an available endpoint, a single send and independent feedback deterministically. Actual model retry behavior, recognizable generated pixel art, live resolution and hardware delivery are unverified until evaluated in Explorer on a supported device. Native language generation should be evaluated before considering any separate image-generation capability.
