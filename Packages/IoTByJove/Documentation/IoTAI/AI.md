# Assistant integration

IoTAI connects an installation to SBJStructuredAI. The application defines its actual equipment and operations, using SBJStructure and SBJLocalization as in other structured applications. The assistant uses the shared semantic catalog, path resolution and typed evidence; it does not maintain separate facility or control schemas.

## Information source

The installation configuration is the structural root. For an existing BLE application with a structured configuration, use the host's information source directly:

```swift
let assistant = SBJAssistant(
	host: host.informationSource(),
	configuration: .init(
		domainInstructions: "You assist the user with the installed equipment.",
		toolScope: .readOnly
	)
)
```

The host supplies the current configuration only while active and not resetting. The adapter returns a read-only structural document and tracks discovery identity, names, connection state and lease changes to invalidate already disclosed paths. It does not collect component values for initial disclosure, build a report, or supply a commit or command handler. The semantic actor resolves paths and reads the selected live values. Topology revisions are not a hardware-feedback or command revision contract.

A repository can hold several concrete facility types. [Facility groups](../IoTFacilities/Facilities.md#typed-installation-groups) retain the types in ordinary Swift declarations, so the static catalog can describe a component without a connected device. Runtime membership comes directly from the repository. The current shared catalog cannot infer all concrete declarations from an existential array; choose typed groups in the actual installation instead of defining a separate AI model. A general heterogeneous structural collection mechanism remains a foundation-level design question.

Use the existing structural visibility, exclusions, hints and nomenclature. Choose observation getters that perform no hardware effects. The installation root should not expose persistence internals or opaque resources; sensitive raw cache and raw tag identifiers are excluded from normal presentation traversal. Host authorization is separate from structural metadata.

## Operations

The current model-facing resolved-path tools support resolution, description and explicitly selected reads. The shared AI package's external command infrastructure does not yet provide model-facing invocation. This integration supplies no execution capability, including discovery, connection, power, stop or calibration commands. Existing manual controls and host lifecycle behavior are unaffected.

Declare meaningful operations at their actual owner using SBJStructure method nomenclature and effect metadata. For example, PowerChannel's real request is an external command; generic structural assignment is not a substitute for it. Once shared model-facing command invocation is supported, connect reviewed, authorized requests to those operations through the shared lifecycle, with current receiver identity, command admission and transport evidence. Do not create synthetic methods, independent control adapters or an application-specific review engine.

Requested settings, delivery receipts and measured feedback remain distinct. An RFID sighting is not evidence of current connectivity. See [power capabilities](../IoTFacilities/PowerCapabilities.md) and [facility ownership](../IoTFacilities/Facilities.md).

## Presentation

Use the reusable [IoTAssistantView](../../Sources/IoTAI/IoTAssistantView.swift) with the BLE host, retained SBJAssistantSession, configuration. It embeds the standard SBJAssistantView, forwards host status messages and shows the event log when inference is unavailable. The application owns the retained session, conversational domain guidance and surrounding pane layout. Do not reproduce the shared transcript, review, availability or composer composition. See [Explorer](../IoTExplorer/Explorer.md) for a sample.

AI is optional. None of the transport, vendor or facility products imports SBJStructuredAI. Actual inference and the resolved-path completion milestone require separate native acceptance.
