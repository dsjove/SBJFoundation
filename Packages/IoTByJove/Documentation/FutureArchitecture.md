# Future architecture

## What would another package let us do?

Consider a controller that asks for half power. The device returns an integer level and a technician wants to inspect the discrepancy. There are three different kinds of information here.

| Information | Owner | Reason |
| --- | --- | --- |
| The active connection, pending command and subscription | IoTByJove | Their lifetimes depend on the peripheral and its transport. |
| A reading captured at a known time | A value supplied to the inspector | Inspection should remain possible after disconnect and should never trigger a write. |
| The decision to apply a new calibration | The host | Applying a change can affect physical hardware. Saving a draft and transmitting a command are separate operations. |

**Keep SBJLocalization as the sole direct local dependency for now.** The most useful first experiment is a read-only inspector for a captured value. It can establish which additional facilities a second consumer would actually reuse. The [dependency graph](../../../Documentation/PackageDependencies.md) records the current build.

## First experiment

1. Build on the existing `IoTNomenclature` set and [SBJLocalization nomenclature](../../SBJLocalization/Documentation/NomenclatureIntegration.md) to distinguish requested level, reported level, connection state and sample age. Keep runtime values separate from titles and explanations. A missing observation must remain distinguishable from a measured zero. The current property default alone cannot establish freshness.
2. In a separate experiment, capture a [sampled RFID detection](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift) as a read-only value. Keep reader time and host receipt time separate. Preserve tag bytes and distinguish the sample count from the flag for another round. Inspect the value through [SBJStructure](../../SBJStructure/Documentation/StructuralModelGuide.md) without retaining a reader. Verify the available descriptors for immutable fields and the representation of binary data.
3. Compare that result with a control snapshot containing requested and reported levels, the scale and the time of the last valid observation. Use [SBJStructuredSemantics](../../SBJStructuredSemantics/README.md) only if consumers need to resolve human concepts such as “reported level” across different device types.

An experiment succeeds if it can inspect disconnected devices, distinguish absence from zero, preserve the original bytes and perform discovery of model fields without sending any command. Test with a recording transport and assert zero sends during inspection. Include a duplicate reading to check whether the source can establish freshness even when the property suppresses an unchanged value.

## Where dependencies would belong

| Candidate | Concrete reason to adopt | Placement |
| --- | --- | --- |
| [SBJStructure](../../SBJStructure/README.md) | Multiple clients need the same inspectable device profile or observation schema. | First try a host-owned value. Consider a separate integration package for shared models. A direct base dependency would bring structural tooling to every transport user. |
| [SBJStructuredSemantics](../../SBJStructuredSemantics/README.md) | A common query must distinguish requested, encoded and measured values across profiles. | Above the structural model, with explicit read operations. |
| [SBJStructuredReport](../../SBJStructuredReport/README.md), [SBJLayout](../../SBJLayout/README.md), [SBJHelp](../../SBJHelp/README.md) | Publish a profile definition, print a measured result or explain a setting. | Reporting and help consumers. A definition report describes fields. It does not supply the current reading. |
| [SBJFileResources](../../SBJFileResources/README.md), [SBJDocuments](../../SBJDocuments/README.md), [SBJTags](../../SBJTags/README.md) | Import a profile, persist a fleet or organize maintenance records. | The host owns file access, storage and classification. RFID identifiers are unrelated to organizational tags. |
| [SBJLocation](../../SBJLocation/README.md), [SBJCamera](../../SBJCamera/README.md), [SBJImaging](../../SBJImaging/README.md) | Attach a position or a photograph to a reading. | Combine independent measurements at capture time. Keep permissions and media handling outside device discovery. |
| [SBJStructuredAI](../../SBJStructuredAI/README.md) | Explain an observed value in the application’s vocabulary. | Consume explicit read-only projections. Keep command authorization and execution in the application. |

An optional SwiftPM target still adds its package dependencies to the containing manifest. If independent resolution matters, use a separate package for the integration. A direct dependency in the base becomes justified when a supported base operation itself requires the other library.

## Controlled properties

A control can be assigned before any reading arrives. Keep the requested value and the returned value visible as separate members. A property wrapper that exposes the request as a scalar would move feedback and reset behind a projected value. It would still need the device, addresses, transformer and default at initialization. The [preview](../Playgrounds/ControlledPropertyPlayground.swift) demonstrates the existing API with delayed feedback.

[@DeviceProperty](DeviceProperty.md) supports the standard paired-channel convention. Keep explicit constructors for other layouts. Observation and command delivery remain in the runtime object.
