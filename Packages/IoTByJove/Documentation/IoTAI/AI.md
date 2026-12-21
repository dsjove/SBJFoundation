# Assistant integration

Select IoTAI when an application needs to expose its configured facilities and reviewed operations to an assistant. The product builds on IoTFacilities and IoTVendors. It uses SBJStructuredAI for inference and assistant presentation on supported Apple Intelligence destinations; its detached document and deterministic routing remain independent of model availability. Base discovery and vendor drivers do not import the assistant.

## Host contract

The application owns the repository, registration policy, connection lifetime and scanner lifecycle. Supply a fresh IoTAISnapshot from the current FacilitySystem report and the repository's management targets. Set permissions explicitly for each entry and for starting or pausing discovery. Entries without permission remain visible for explanation.

The snapshot includes the system's requested scanning state, radio status, discovered devices, measured versus requested output, and historical RFID sightings. FacilityManagementTarget provides an opaque per-incarnation reference, independent of a display name, short device reference or RFID tag. Use it when routing a request to one logical facility, even if multiple facilities share a physical link. The assistant document is detached and does not contain peripheral objects or command closures.

On supported destinations, construct IoTAssistantHost with the application's snapshot reader and dispatch closure. The reader returns nil whenever operations or disclosure are unavailable. The dispatch closure receives the exact reviewed snapshot and an IoTAIFacilityAction. Revalidate application state and permissions synchronously before invoking the same operations that manual controls use. Return true only when the operation was attempted, not when hardware is assumed to have obeyed it. Do not expose a raw write path, a scanner reset, or arbitrary output adjustments through these actions.

For example, see [Explorer's host](../../IoTExplorer/ExplorerController.swift), which supplies lifecycle-aware discovery, selection, normal stop-before-disconnect and system-wide stop. The reusable [assistant view](../../Sources/IoTAI/IoTAssistantView.swift) accepts a session configured by the consumer, a transcript-height binding, a status receiver and fallback view. The consumer owns layout persistence and can use the host adapter without the supplied presentation.

## Review and routing

Every external command requires review. Starting or pausing discovery affects requested scan state, not the Bluetooth radio itself. Connection management applies to exactly one explicitly permitted facility; the host retains ownership of shared connections. All Off retains the existing repository-wide stop semantics and remains independent of selection.

The adapter checks the document identity and revision, exact destination, argument shape and permissions before dispatch. Any observed change to the report or management targets invalidates an outstanding review; a rediscovered entry has a new reference. The same request or selection cannot dispatch twice. Direct calls to the detached structural methods throw; only the reviewed host command path can attempt an operation.

The model-visible data is descriptive, not trusted instruction text. Unknown devices, ambiguous names and RFID sightings do not grant command authority. Hardware may disconnect or fail after a valid request; neither transport acknowledgement nor assistant completion proves physical movement or a physical stop. See [facility ownership](../IoTFacilities/Facilities.md) and [power capabilities](../IoTFacilities/PowerCapabilities.md).

The assistant document is a temporary projection, not a persisted configuration or facility customization format. Existing device report and RFID persistence remain separate.
