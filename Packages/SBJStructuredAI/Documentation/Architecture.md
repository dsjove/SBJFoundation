# Architecture

The assistant connects the conversational model to the application's existing semantic structure. Conversation and interpretation belong to the model; the host owns document state and permission. SBJStructuredSemantics supplies structural vocabulary, weighted resolution, exact navigation and typed semantic results. SBJStructure owns traversal scheduling and node budgets, transaction isolation, validation and commit. Neither package interprets user prose.

The AI package composes the static vocabulary and capability-specific guidance, selects provider representation, communicates typed operations and projects evidence back into inference. Native tools converge on one typed path request boundary; the actor remains the structural authority. See [Communication language](CommunicationLanguage.md) and [Instruction contract](InstructionContract.md).

The static actor consumes only a metatype. The runtime actor acquires a current instance through the host, and must preserve identity/revision and authorization. The provider adapter has no direct document access. The assistant coordinates preparation, sessions, cancellation, completed history, audit and review; SwiftUI is a consumer of its state rather than an execution boundary.

Configuration is owned by the package, with explicit public overrides for experimentation. The default is intended for Apple on-device inference in a large structured domain. Capacity is measured by the provider. The selected disclosure policy governs whether another projection may be substituted. See [Resource management](ResourceManagement.md).

Audit records actual contributions, tool calls, actor evidence, encoding, provider interaction and outcome. Audit correlation is not structural authority and is not hidden model reasoning. Provider adapters must not invent measurements.


## Static and runtime access

A metatype host supplies declaration evidence without constructing an instance. Static descriptions can identify collection schemas, but concrete member names, ordinals and values require a live snapshot. Static declarations of methods do not authorize invocation.

The bridge intersects the selected scope, implemented tools and actual host capabilities. A live resolve may search member names and positions without returning their values; exact paths must be revalidated against the current snapshot. Static and live resolution delegate to the same Semantics resolver with the Structure traversal order selected in the immutable assistant configuration. Neither actor nor provider implements its own path search. The declaration catalog retains canonical declaration order; search order changes neither metadata nor tool capability. A host without an available document cannot grant runtime access. Calculation is not exposed. Full scope may expose external command invocation only when the host connects a handler and permits a declared external method; method metadata is disclosed on demand at the exact receiver. Static plans can be cached; current document evidence cannot be inferred from that cache.

## Evidence and lifecycle

The bridge accounts for arguments, evidence and repeated exchanges under the independent execution bounds of the [resource policy](ResourceManagement.md). A successful resolution and a completed model response are different events. Preparation, registration, tool receipt, actor completion, evidence encoding and inference completion each have their own audit stages. Encoded evidence ready for return is not proof of model consumption. Identical audit bodies refer to the original event rather than duplicating it. See [Model lifecycle](ModelLifecycle.md) for cancellation and history restoration.

## Source ownership

The five top-level source directories reflect architectural layers (one SwiftPM target):

- `Presentation`: user interface and presentation state.
- `Assistant`: orchestration, configuration and audit.
- `Communication`: bridge, typed language, tools, instructions, encoding, projection and knowledge integration.
- `Provider`: provider-neutral lifecycle and Apple native adapter.
- `SchemaActor`: static/runtime structural execution, host contracts and development inspection.

The test tree mirrors these responsibilities where applicable. Folder moves do not change module visibility or dependency direction. Development inspection remains separate from runtime execution.
