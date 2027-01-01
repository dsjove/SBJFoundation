# Assistant integration

IoTAI connects an installation to SBJStructuredAI. The application defines its actual equipment and operations, using SBJStructure and SBJLocalization as in other structured applications. The assistant uses the shared semantic catalog, path resolution and typed evidence; it does not maintain separate facility or control schemas.

## Information source

The installation configuration is the structural root. For an existing BLE application with a structured configuration, use the host's information source directly:

```swift
let assistant = SBJAssistant(
	host: host.informationSource(),
	configuration: .init(
		domainInstructions: "You assist the user with the installed equipment.",
		toolScope: .full,
		traversalOrder: .siblingFirst
	)
)
```

The host supplies the current configuration only while active and not resetting. The adapter supplies the actual live structural model and tracks discovery identity, names, connection state and lease changes to invalidate already disclosed paths. It does not collect component values for initial disclosure, build a report, or supply a commit or command handler. The semantic actor resolves paths, reads selected live values and delegates admitted assignments to the shared prospective transaction. The host selects prospectiveAutomatic; a read-only tool scope remains available. Topology revisions are not a hardware-feedback or command revision contract.

A repository can hold several concrete facility types. [Facility groups](../IoTFacilities/Facilities.md#typed-installation-groups) retain the types in ordinary Swift declarations, so the static catalog can describe a component without a connected device. Runtime membership comes directly from the repository. The current shared catalog cannot infer all concrete declarations from an existential array; choose typed groups in the actual installation instead of defining a separate AI model. A general heterogeneous structural collection mechanism remains a foundation-level design question.

Use the existing structural visibility, exclusions, hints and nomenclature. Choose observation getters that perform no hardware effects. The installation root should not expose persistence internals or opaque resources; sensitive raw cache and raw tag identifiers are excluded from normal presentation traversal. Host authorization is separate from structural metadata.

## Operations

The shared AI package registers the generic tools according to model capabilities, configuration and host authority. The application does not enumerate tools or insert device-specific schemas. Explorer selects sibling-first traversal; SBJStructure owns traversal and SBJStructuredSemantics owns resolution. The assistant receives only the semantic projection needed for the operation.

The live facility Connected property reads observed connection state; writing true or false requests the existing host connection lifecycle, including normal shutdown. PowerChannel exposes its structural property overlay: reads obtain feedback, writes reach the existing control setter. Children remain inspectable, including requested power and observed feedback. For these owners, prospective validation checks the proposed value and current admission before any setter executes. Valid assignments use the live host’s automatic transaction mode without a detached copy or review sheet. The Arduino Display similarly reads reported frames and writes complete typed image values through its existing register send; its custom scalar format is discoverable with the same generic tooling. The normal UI and AI use the same request paths and transport codecs. This does not grant arbitrary method invocation, calibration, or device-specific command routes.

Requested settings, delivery receipts and measured feedback remain distinct. Current RFID feedback is not evidence of tagged equipment connectivity. No historical location is inferred when the reader clears or disconnects. See [power capabilities](../IoTFacilities/PowerCapabilities.md) and [facility ownership](../IoTFacilities/Facilities.md).

## Presentation

Use the reusable [IoTAssistantView](../../Sources/IoTAI/IoTAssistantView.swift) with the BLE host, retained SBJAssistantSession, configuration. It embeds the standard SBJAssistantView, forwards host status messages and shows the event log when inference is unavailable. The application owns the retained session, conversational domain guidance and surrounding pane layout. Do not reproduce the shared transcript, review, availability or composer composition. See [Explorer](../IoTExplorer/Explorer.md) for a sample.

AI is optional. None of the transport, vendor or facility products imports SBJStructuredAI. Actual inference and the resolved-path completion milestone require separate native acceptance.
