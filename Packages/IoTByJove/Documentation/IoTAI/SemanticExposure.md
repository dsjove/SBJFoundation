# Explorer semantic exposure

The actual configuration, typed facility groups and live components form the information source. No detached AI model, custom tools or Explorer test target is introduced.

- Facility names and group nomenclature support discovery independently of selection or connection. Connected reads the observed connection state and writes through the facility host's existing connection/disconnection lifecycle. Raw BLE connect is not an alternative host operation.
- The installed Cube has one logical Motor (port A) and Lights (ports B and C). The logical names identify outputs; port labels and Motor role / Lighting role are descriptive wiring and classification. The motor remains Double in percent, from -100 to 100; lighting is 0 to 100.
- A PowerChannel property overlay presents a single projected value for the owner, reading optional feedback and writing through control. Its children remain inspectable. Requested power is not a measurement. The Cube has no measured power provider.
- SBJStructure owns traversal. Explorer selects sibling-first through SBJAIConfiguration, and the semantic resolver prefers full supplied-key matches to partial matches. Shared tools follow model capability, scope and host authority. The app does not hard-code tool names or register device-specific tools.
- The host uses prospectiveAutomatic. The owner checks value constraints and current admission before a setter runs. Valid assignments execute directly without a human review step. Requests do not guarantee a physical result.

The vendor uses its field-tested feedback-paced UART exchange. No production launch-argument experiment changes delivery behavior or logs raw device data. The generic transport retains write-only support for other protocols.

See [assistant integration](AI.md), [structural modeling](../StructuralModeling.md), and [Explorer acceptance](../IoTExplorer/Testing.md). Measure native completion separately from deterministic validation and dispatch, and verify equipment behavior on the deployed hardware.
