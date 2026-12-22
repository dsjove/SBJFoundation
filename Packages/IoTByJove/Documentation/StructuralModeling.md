# Structural modeling of equipment

SBJStructure describes the public data and operations of a model. Structural equivalence, content, validation, presentation and command admission answer different questions. The framework does not infer permission or device readiness from any of them.

## Content and equivalence

Use the default macro for ordinary values, including a zero address, zero-power command, a capability bitmask, and a dark matrix. They describe real values. Configuration collections can have no content: for example a wiring with no installed outputs. That does not make the configuration invalid. Plain enum cases are already meaningful discriminants, so an explicit content opt-out on a case catalog is redundant.

A reference model may have content even when structural comparison is undefined. Device names and controlled properties retain their content contract. A register's content is its decoded observation, not its address. An RFID reader has content when it has a valid current tag; a battery monitor has content when it has a voltage observation. An Arduino display has the content of its frame, and a Jove controller component has the content of its registers. A missing observation is distinct from a reported zero, an all-dark frame, or an undocked state. These overrides are deliberately independent of validation and transport readiness.

There are two reasons to disable content rather than use the default:

- A resource owner, scanner, peripheral, connection session or facility owns equipment and lifecycle rather than document fields. An empty discovery list, a disconnected facility, an absent transmitter, or optional components awaiting connection are normal states. Recursive empty-content inspection would classify the *operational graph* as incomplete when those states are legitimate. These owners remain inspectable and validatable. The typed component groups inside them can have content.
- The identity transformer has no state. Event discriminants such as connection and name-write outcomes may contain a nil error or name, and a UART outcome may contain an empty response. These represent observations of an event, not partially filled records. They do not need a content-completeness classification.

A live reference or route cannot generally be compared as a detached value: its callbacks, ownership, command generations and hardware state are not structural identity. Keep the equivalence opt-out on such owners. Preserve comparison for addresses, value commands, descriptors, configured output models and snapshots. A write result containing an opaque Error does not claim structural equivalence.

## Exclusions

Do not exclude an observation merely because it is read-only, computed, or not yet used by an assistant. For example connection eligibility, component generation and request revision are discoverable facts. Host authorization determines whether a declared operation can be executed.

Keep exclusions for specific reasons:

- **One representation:** DeviceAddress exposes its four canonical numeric selectors, not another copy of the existential selectors and packed integer. BLE identities expose canonical UUID text rather than CoreBluetooth objects. Aliases such as a facility's reader/display shortcut or names forwarded from DeviceNames need not repeat their canonical branch. Derived byte counts, packed words, descriptions and alternate role projections are likewise representations, not independent fields.
- **Resource or side effect:** lazy connection/session access, internal callbacks, subscription infrastructure, images/bundles and platform endpoints are implementation resources, not editable equipment state.
- **Disclosure:** raw characteristic cache and decoded text may contain serial numbers; raw advertisement data, tag identities and the entire shared location registry may identify other equipment. The reporting path applies host disclosure policy. Do not expose these through an unrestricted structural snapshot. Diagnostic text can remain in structure for debugging while excluded from presentation.
- **Operation ownership:** command, stop, teardown, calibration and reset functions that already have a dedicated request/control path should not become an alternative route through generic structural mutation. The writable PowerChannel.control is an alias for an actual request; the declared requested/feedback facts remain read-only. Declare supported external commands at their actual owner, such as PowerChannel.request; use the existing ControlledProperty strategies rather than manufacturing another setter.
- **Report projections:** operational reports and routing evidence are constructed by the reporting contract; copying them back into component metadata would duplicate state and potentially bypass report disclosure.

The [assistant integration](IoTAI/AI.md) relies on local structural metadata and the shared information-source contract. Exclusion is not a replacement for validation or authorization. A structured member alone cannot issue hardware commands.

