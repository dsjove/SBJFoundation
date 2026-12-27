# Structural modeling of equipment

SBJStructure describes the public data and operations of a model. Structural equivalence, content, validation, presentation and command admission answer different questions. The framework does not infer permission or device readiness from any of them.

## Content and equivalence

Use the default macro for ordinary values, including a zero address, zero-power command, a capability bitmask, and a dark matrix. They describe real values. Configuration collections can have no content: for example a wiring with no installed outputs. That does not make the configuration invalid. Plain enum cases are already meaningful discriminants, so an explicit content opt-out on a case catalog is redundant.

A reference model may have content even when structural comparison is undefined. Device names and controlled properties retain their content contract. A register's content is its decoded observation, not its address. An RFID reader has content when it has a valid current tag; a battery monitor has content when it has a voltage observation. An Arduino display has the content of its frame, and a Jove controller component has the content of its registers. A missing observation is distinct from a reported zero, an all-dark frame, or an undocked state. These overrides are deliberately independent of validation and transport readiness.

The content contract also applies to live observational models. A disconnected device still has identity and configuration. A typed facility group has content when it contains a facility with content; an empty group is a legitimate empty collection, not an invalid installation. A configured camera endpoint has content without making a network request. Use the generated check for safe observational getters rather than opting out just because a type owns a resource.

Opt out only when the content question is not meaningful for the type or recursive content inspection would evaluate resource-creating getters or host callbacks. For example, a session's lazy component factory, a transmitter's availability closure, and a caller-supplied facility projection are operational boundaries, not document fields. These boundaries still support explicitly selected structural inspection.

The identity transformer has no state. Some event discriminants carry optional error details or empty response payloads; a disconnected state with no error is still a complete event. Content-completeness traversal does not describe these outcomes. Retain the opt-out for these event types rather than using an artificial always-true field.

A live reference or route cannot generally be compared as a detached value: its callbacks, ownership, command generations and hardware state are not structural identity. Keep the equivalence opt-out on such owners. Preserve comparison for addresses, value commands, descriptors, configured output models and snapshots. A write result containing an opaque Error does not claim structural equivalence.

## Exclusions

Do not exclude an observation merely because it is read-only, computed, or not yet used by an assistant. For example connection eligibility, component generation and request revision are discoverable facts. Host authorization determines whether a declared operation can be executed.

Use Swift access control first. Private and fileprivate instance members are already absent from structural metadata; no exclusion is needed. A private setter does not hide a readable property. Keep meaningful state discoverable even if only read-only. Use a private static nomenclature declaration when it only supplies generated metadata, and expose the shared metadata lookup rather than the individual constant. Structural equivalence remains a separate stored-state contract.

Keep exclusions for specific reasons when a member must remain accessible outside its defining type:

- **One representation:** DeviceAddress exposes its four canonical numeric selectors, not another copy of the typed selectors. The packed integer is private. BLE identities expose canonical UUID text rather than CoreBluetooth objects. Device naming convenience properties are shared by DeviceIdentifiable; the canonical structural branch is DeviceNames. Reuse transport-owned name nomenclature for the corresponding detached report fields. Access facility components through their declared component group. Public serialization witnesses, descriptions and alternate role projections are representations, not independent fields.
- **Resource or side effect:** lazy connection/session access, externally required lifecycle hooks, images/bundles and platform endpoints are implementation resources, not editable equipment state.
- **Disclosure:** raw characteristic cache and decoded text may contain serial numbers; raw advertisement data, tag identities and the entire shared location registry may identify other equipment. The reporting path applies host disclosure policy. Do not expose these through an unrestricted structural snapshot. Diagnostic text can remain in structure for debugging while excluded from presentation.
- **Operation ownership:** command, stop, teardown, calibration and reset functions that already have a dedicated request/control path should not become an alternative route through generic structural mutation. PowerChannel declares a structural property overlay reading feedback and writing through the existing control setter. The owner has both a projected value and inspectable children; no second command implementation is introduced. Requested power and measured feedback remain independently readable. Live property assignment requires generated value validation and the owner’s prospective invariant check before the setter runs. The manual control and overlay share the existing request path. Exclude the command helper from structural methods to avoid alternative dispatch routes. Facility Connected similarly reads observed connection state and requests the host’s existing lifecycle through its setter. Structural visibility alone is not authorization. Async operations are not candidates for the current synchronous method generator; only declared operations with nomenclature participate.
- **Report projections:** operational reports and routing evidence are constructed by the reporting contract; copying them back into component metadata would duplicate state and potentially bypass report disclosure.

The [assistant integration](IoTAI/AI.md) relies on local structural metadata and the shared information-source contract. Exclusion is not a replacement for validation or authorization. A structured member alone cannot issue hardware commands.

