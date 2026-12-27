# Resource management

Provider token counts are facts supplied by the selected provider, not estimates from characters or bytes. Unknown measurements remain nil. Static schema projection, runtime traversal and result pagination, encoding limits, context occupancy, response reservation, and transcript restoration are separate policies.

The selected disclosure policy determines resource handling. Explicit nonautomatic selections report a resource failure if their projection cannot fit; automatic vocabulary-preferred selection permits discovery fallback. Discovery alone is also supported. See [Knowledge integration](KnowledgeIntegration.md) for the use-case default. The bridge caches compatible static plans and reevaluates fit for each prompt. Initial disclosure contains no runtime values or identities. Actual rendered inference occupancy can differ from registration measurements.

The public `SBJAIConfiguration` owns the vocabulary admission and response reserves. The automatic vocabulary admission reserve is total remaining capacity required after registration and prompt; the response reserve is its lower bound. The response reserve applies to registration admission and measured reuse checks; it is not a running estimate of tool inference capacity. `SBJAIResourceLimits` owns the independent communication limits. The provider owns measured context capacity; lowering a configured reserve does not enlarge it or guarantee successful inference.

Both text-only and structural sessions use measured capacity, prompt size, registration size and transcript occupancy when available. A session that cannot accommodate the prompt and response reserve is replaced; an independent exchange bound applies when occupancy is unknown. Session replacement never replays an uncertain operation. Native context exhaustion can reset idle rolled-back history for one compatible read-only retry. Text-only context exhaustion permits one retry with minimal completed history; read-only structural recovery may use smaller automatic disclosure if selected. Effect-capable turns are not retried automatically.

Restoration selects a contiguous suffix of completed turns, bounded by history transport bytes and whole-turn count. An omission notice is included in the byte budget. Native transcript roles are restored; the model determines actual occupancy. Failed, cancelled and provisional turns and the audit journal are not restored. Current values are reacquired, not inferred from historical answers. History is projected without semantic condensation. Runtime address validity remains independent of restoration.

Turns have a configurable watchdog; structural exchanges additionally have a shared tool-call count, individual and cumulative argument and evidence limits, without a second estimated inference token budget. Argument and turn bounds are enforced before actor dispatch at the native tool boundary. Structural depth and node bounds remain independent. Evidence limits require smaller pages or facets, not an inferred answer. Native callbacks may overlap; admission reserves argument and call limits synchronously, and the execution boundary serializes actor dispatch and evidence accounting. Cancellation or turn invalidation wakes waiting callbacks. Repeated identical exchanges without progress are bounded. At the normal bound, or a review/indeterminate receipt, the native profile requests synthesis without additional tools; hard limits remain for already-issued or noncompliant requests. Structural traversal and actor evidence bounds remain separate. Structure owns traversal scheduling; AI passes the configured order to Semantics and does not reschedule work. Full-match selection and compact resolution evidence reduce response disclosure, not initial tool registration; measure both independently. Provider-specific measurements and effective configuration are recorded in the audit; no byte-to-token equivalence is asserted.

Effect receipts are recorded independently of delivery. If delivery cannot fit, `executionEvidenceLimit` ends inference and directs the consumer to the execution audit; it does not imply an unsuccessful commit or dispatch. Do not retry an operation to recover a lost acknowledgment.

The response reservation used in context budgeting is distinct from the maximum native generation length, configured in the resource limits. The latter bounds response generation; it is not a measurement of actual output.

These are deterministic engineering policies. Actual response quality, token/latency tradeoffs and preferred settings require live evaluation on supported hardware. See [Testing](Testing.md) and [Model lifecycle](ModelLifecycle.md).


A user turn exports a single resource-statistics block. It contains provider-reported token measurements, preparation candidate and stage headings, exchange correlation, and calculated capacity/reservation/headroom metrics. Measurements of individual contributions need not sum to the measured registration transcript. A negative initial budget headroom indicates a deficit. Unknown token measurements may include byte sizes as fallback diagnostics; known token counts suppress the corresponding byte statistic. Independent encoding and transport byte limits still apply. The block is updated during the turn, including failed registration, and does not replace the authoritative communication and execution events.

Apple registration diagnostics retain the aggregate native instruction/tool transcript measurement, separate instruction and tool-array counts, and exact prepared schema observations. Per-tool standalone and marginal token passes have been removed from production preparation: they do not determine admission. Actual input and output usage is reported by the native response; diagnostic JSON bytes are independent communication bounds rather than model-token estimates.

Mutation registration must fit on its own merits under the same admission rules and leave working headroom for discovery, typed evidence, execution and the answer. Neither tool count nor a smaller reserve establishes usability. Reject universally unrolled operand families; compare actual combined native registration with the same vocabulary and read baseline, then measure the entire dialogue. See [Apple tool integration](AppleToolIntegration.md) for the experiment and [Development status](DevelopmentStatus.md) for the measured failure.

Phase 6A: resource bounds and token reserves are internal framework policy; deterministic tests may override them through the internal configuration initializer. Existing defaults are unchanged.

Phase 6C: evidence byte limits measure the canonical evidence tree rendered as flow text, consistently across providers. They do not measure Apple JSON serialization bytes or tokens. Argument limits still use the larger of the provider diagnostic and typed request descriptions. Oversized non-receipt evidence is replaced once with a bounded resource failure; effect receipts are retained in the audit even when their delivery must be compacted or terminated.


Initial vocabulary is counted in native registration; no separate static context message or supplementary nomenclature admission pass is constructed.

## Failure observation contract

Audit the stage that actually observed the failure. The journal is independent of
model instructions, schema registration, feedback codes and native transcript
history. It does not grant authority, retry an effect or turn a failed measurement
into a zero. Use the same conversation, turn and local exchange IDs wherever the
stage has that identity; an Apple invocation ID is not an application exchange ID.

| Boundary | Observation | Meaning |
| --- | --- | --- |
| Assistant admission, preparation, registration, session creation/prewarm, model availability, input rendering or provider inference | Lifecycle with stage and observed reason; resource measurements remain known or unknown | A turn may fail before any structural request. |
| Native argument decoding | Tool rejection and encoded failure evidence, same adapter-local callback ID | No typed actor request was admitted. Record argument byte count rather than copying rejected argument content. This records the existing native rejection path, not new resource admission. |
| Bridge admission (call count, duplicate ID, individual/cumulative argument bytes, execution gate or cancellation) | Tool rejection with local exchange and reason | No actor dispatch for that callback. An admitted tool request remains a separate observation. |
| Tool scope and typed request validation | Tool rejection, then bounded failure evidence if deliverable | The actor was not called. |
| Actor execution | Actor request and typed response; execution receipt separately for write, transform and invoke | Typed reasons preserve authorization, address, revision and validation failures. No match, partial resolution and incomplete expansion are semantic evidence, not provider failures. A receipt describes actual observed review, commit, dispatch or acknowledgment state, not inferred hardware confirmation. |
| Evidence size, repetitive evidence or interrupted return | Lifecycle with attempted size or repeat count and delivery decision; encoded evidence only if prepared for return | A replacement resource failure is not the original response. An effect receipt remains authoritative even if its evidence cannot be returned. Do not replay the operation. |
| Native continuation, collection or final response | Native profile observations, provider error/response and session lifecycle | Evidence prepared for return is not proof that native inference consumed it or completed an answer. Framework error rollback is not host rollback. |
| Host review, cancellation, timeout or external host/presentation failure | Review, execution or lifecycle observations | If an effect-capable actor request is still outstanding at turn closure, record that its outcome was not observed, not that it failed or was reversed. |

These are observation boundaries, not additional execution stages. Existing exact
audit-body deduplication and resource aggregation apply. Error strings in the
technical audit are diagnostic, not model inputs or typed feedback codes.
Late observations from a revoked turn are intentionally suppressed; neither
the absence of a receipt nor a timeout proves an external command had no effect.
Only authoritative host feedback can establish its later outcome. Native
measurements, generation, timeouts and tool selection can fail nondeterministically;
deterministic tests must assert the correct audit/authority behavior under the
injected failure, not enforce a particular live model trajectory.
