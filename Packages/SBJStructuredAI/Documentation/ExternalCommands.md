# External commands

A live host explicitly supplies an `SBJAICommandHandler` and authorizes methods classified `.externalCommand`. The actor resolves an exact revision-bound receiver and overload, validates typed arguments against the declared signature, and asks the handler to resolve a stable destination. Preparation and authorization callbacks must be side-effect-free. No command is invoked during planning. Mutating command declarations are rejected; document changes belong to transactions.

The handler chooses review (default) or explicit automatic dispatch via `requiresReview`. The same candidate ID is used for review and dispatch. Approval consumes the pending candidate; rejection performs no dispatch. The actor checks current revision, receiver identity, destination and authorization before dispatch. Use the request ID as a durable idempotency key at the host transport boundary. A handler must deliver an authoritative acknowledgment and must not treat a timeout as proof of nonexecution.

Dispatch does not prove execution. The lifecycle reports `executed`, `notExecuted`, or `indeterminate` through assistant events and audit. Indeterminate outcomes block subsequent dispatch until a definitive acknowledgment arrives. The assistant's lifecycle persists across conversation resets; host implementations must persist idempotency across assistant recreation and process restarts. No automatic context-limit retry is allowed in effect-capable sessions. Cancellation cannot roll back an external effect.

The default review view displays command destination, method, receiver, revision and arguments. Both tool strategies translate to the canonical execution DSL. The host owns the actual transport and side effects.

## Development sample and acknowledgment history

The shared recipe sample declares `requestRecipePrint(copies:)`. The development playgrounds validate 1–5 copies and increment a simulated counter on dispatch; no real printer is contacted. Install the supplied SBJStructure sample update before running these exercises.

Synchronous acknowledgment becomes a receipt when available at dispatch return. Later acknowledgment is observable through `commandAcknowledgments`, events and audit, and supplied as explicitly labeled host evidence in subsequent model input. Acknowledgment history persists across conversation reset; durable host idempotency remains the consumer's responsibility. Long acknowledgment histories may consume context resources and need explicit retention/resource policy in a future revision.
