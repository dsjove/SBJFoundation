# External commands


External commands operate on live systems rather than on candidate documents. They never run as a structural method invocation, calculation, document preview, setter or persistence transaction. The host owns physical safety, permissions, interlocks, addressing and authoritative equipment acknowledgments.

## Declare and authorize

Expose a nomenclature-defined structural method with `SBJStructuralMethodEffect.externalCommand`. Guided and custom-guided reasoning can choose `proposeCommand` with the canonical method path, resolved receiver and ordered JSON arguments. `SBJAIConfiguration.Reasoning.methodAuthorization` must explicitly authorize that overload and `.command` intent. Unspecified effects and other intents cannot dispatch a command. The structural method body is **not invoked by the assistant**. Autonomous property tools do not propose or execute external commands.

The assistant checks the parameter Swift types, resolves the receiver against the isolated snapshot and preserves the source document identity/revision. The resulting `SBJAICommandSelection` includes canonical declaration and resolved paths, receiver identities, positional status, parameter titles, argument data and a turn-specific request ID. It is not a physical device address.

## Host integration

Create and retain a `SBJAICommandExecution` for each independent command domain. Supply it as `commands:` to the assistant factory; it can outlive a conversation or assistant. The handler maps the validated selection to an exact host command name and stable device identifier, verifies the requested operation, and dispatches only after approval. For example:

```swift
let commands = SBJAICommandExecution(
    handler: .init(
        resolve: { selection in try equipment.resolve(selection) },
        validate: { request in try equipment.validate(request) },
        authorize: { request in equipment.isAuthorized(request) },
        dispatch: { request, completion in
            equipment.dispatch(request, completion: completion)
        }
    ),
    timeout: .seconds(10)
)
let assistant = try await SBJAIAvailability.makeAssistant(
    document: documentAccess,
    configuration: configuration,
    commands: commands
)
```

`equipment`, `snapshot` and `configuration` are application-owned. The configuration selects guided reasoning and supplies the explicit method authorization described above. Resolution, validation and authorization must be side-effect-free; they may run more than once. The resolver must translate structural member identities (including revision-scoped positions) to stable equipment IDs and reject ambiguous or unavailable receivers. Never send a model-provided display name or positional index directly to equipment. The host validates command-specific ranges, permissions and current device state at approval and enforces safety again at the physical dispatch boundary. Dispatch starts promptly on the main actor and may complete asynchronously; it invokes the main-actor completion with an authoritative outcome. Use `request.id` for durable deduplication at the device adapter boundary, including across process or executor lifetimes.

A document may be read-only while command execution is authorized. Conversely, document edit permission is not permission to operate equipment. The assistant's document `approve()` and `reject()` do not act on commands.

## Review and lifecycle

`SBJAssistantView` displays command name, stable target, parameter titles and the exact JSON argument array in a distinct command review. A custom host presentation can observe `assistant.commands?.state` and call `approve(id:)` or `reject(id:)` only in response to explicit user review of the exact request. Approval rechecks source document/request currency, authorization and validation before dispatch. Stale proposals, cancellation before approval, reset and deactivation discard unapproved commands. The model cannot approve its own proposal or create a device receipt. A proposal does not mean the equipment has changed state.

| State | Meaning |
| --- | --- |
| `idle` | No command has been proposed. |
| `awaitingApproval` | Immutable resolved operation available for review; nothing dispatched. |
| `awaitingAcknowledgment` | Dispatch was requested once; equipment outcome is not known yet. |
| `uncertain` | Timeout, stopped wait, or indeterminate acknowledgment. Further commands are blocked. |
| `completed` | The adapter confirmed execution or confirmed no execution. |
| `rejected` | Review cancelled or approval validation failed before dispatch. |

An executor permits one outstanding command and prevents reusing reviewed IDs for its lifetime. There is no automatic command retry. An acknowledgment may be `.executed`, `.notExecuted`, or `.indeterminate`. A network failure or elapsed timeout is not evidence of non-execution. `stopWaiting(id:)` stops waiting, not the equipment, and leaves the command uncertain. The host can reconcile uncertain commands using `reconcile(id:acknowledgment:)` only after obtaining authoritative evidence; late definitive acknowledgments remain valid. Duplicate or unrelated acknowledgments do not alter the completed result. Reset, deactivation and conversation cancellation do not cancel a physical operation already dispatched. Emergency stops and independent device recovery controls belong to the host and must remain available regardless of assistant state.

The observable executor state is the authoritative latest command receipt; it is separate from the conversation and document mutation history. The assistant does not synthesize claims of execution from a command proposal. To answer a subsequent equipment-state question, expose current confirmed equipment state through the normal host document read contract. Keep any durable audit history and reconciliation state in the host/device adapter.
