# Automatic communication and audit


The [Design principles](DesignPrinciples.md) define the normative responsibility boundaries. This document describes the communication contract and the implementation's observational records. It does not introduce new reasoning, retrieval, mutation, authorization or recovery behavior.

## The interaction contract

SBJStructuredAI is a conversation involving a human, an LLM, and a deterministic traditional software actor. The reasoning strategy coordinates the automatic exchange. This is a core design, not a mechanism for compensating for individual model failures.

| Participant | Responsibility |
| --- | --- |
| Human | Express intent; clarify when asked; review and confirm or reject actual proposed changes. |
| LLM | Interpret current expression and references; decide what information and operations are needed; choose structured requests; interpret facts and errors; revise its own decisions; reason over authoritative results. |
| Reasoning strategy | Orchestrate supported exchanges, deliver instructions and context, coordinate discovery and recovery within the existing resource constraints. |
| Deterministic actor | Answer structural questions, resolve exact addresses, validate arguments and domain invariants, enforce authorization and limits, stage changes, return facts and errors, commit only a human-confirmed valid candidate. |
| Domain model | Provide structural content, nomenclature, business behavior and invariants. |
| Content owner | Provide current document content and atomically accept or reject approved replacements; own storage and presentation lifecycle. |

Actor-to-LLM communication includes workflow instructions and operation contracts, facts and nomenclature, optional advisory hints, actual results, typed errors and precise correction feedback. LLM-to-actor communication consists of selected structured operations, discovery questions, addresses and arguments. The actor can explain why a request is invalid and the LLM can correct it. Neither a relevance score nor a valid structural decision proves that the user's intended target was selected. The actor does not infer a replacement operation from language. A structurally valid but semantically wrong selection remains a model evaluation failure.

Boundaries for giving up are equally important. The actor owns context limits, token preflight, page limits, attempt and no-progress checks, cooperative deadlines and terminal outcomes. It may return a resource limitation or unresolved result rather than continue indefinitely. These limits are orchestration policy, not linguistic classification. They must be observable and documented, not interpreted as semantic confidence. The audit changes no existing limits.

For example, the normal guided coordinator uses a 60-second cooperative deadline and twelve interpretation exchanges with a separate three-failure recovery limit. Apple guided interpretation and specialized generation preflight use half the reported context capacity; synthesis uses three quarters. Native context recovery permits at most one retry and does not replay a staged mutation. These are existing implementation bounds, not universal requirements for every provider. A provider call that does not return or honor cancellation cannot be forcibly interrupted by a cooperative deadline.

## The audit journal

`SBJAssistantAuditJournal` retains `SBJAssistantAuditTurn` values, exposed by `SBJAssistantPresenting.communicationAudit`. A turn begins when a detached document has been obtained and a request is accepted. Its record contains:

| Record | Contents |
| --- | --- |
| Identity | Turn UUID, human expression, start date, source document revision, provider name, strategy, framework build fingerprint. |
| Lifecycle and communication | Configuration and provider-reported capabilities, native submitted prompt and installed instruction text, actor outcomes and presented results, interruption/error information, candidate receipt and review disposition. |
| Request diagnostics | Existing snapshot metrics, selected encoding, retrieval hints and scores, candidate/visible projection information, structured decisions and selectors, feedback, execution evidence and durations, resource bounds and observed stopping reasons. |
| Provider transcript | Provider-reported native history when available, separately labeled; may contain prior turns or omit a failed turn. |
| Status | Most recent observed request or review disposition. Read the events to distinguish request termination from a previously accepted content change or device acknowledgment. |

The guided working trace records host-visible strategy input, selected/rejected decisions, actual correction feedback, execution outcomes and, for the Apple adapter, exact instruction/prompt strings passed to generation, raw decoded fields (including successful typed replacement extraction), returned answers, reported token counts and errors. Host projection is not proof of provider delivery. Custom strategies expose host-level information and are not claimed to have submitted a particular provider prompt. Native tool execution traces record actual invocations, arguments, returned results or errors and durations, independently of provider history.

For every staged document change the journal records the exact deterministic receipt, including side effects, and the later human approval, rejection, stale discard or commit failure. The content-acceptance outcome is recorded separately from the LLM's reply and from application storage success. The transaction implementation and confirmation view are unchanged. External command records distinguish review, dispatch, acknowledgment, uncertainty and rejection; a late acknowledgment attaches to its original turn while that record remains retained. The device outcome is not inferred from an LLM response.

### Retention and privacy

The journal is in memory for the active assistant conversation and current document identity. New requests and same-document revisions, including successful commits, do not erase earlier turn records. Reset, deactivation and document identity changes clear the journal. Cancelled or invalidated requests freeze available evidence before cancellation, and outstanding provider calls may still unwind; late inference results are not attributed to a newer turn. Command acknowledgments are independent of request cancellation and may update the original record if still present. The original model context, history, evaluation metrics and actor policy do not consult the journal. There is no automatic disk persistence, network transmission or durable compliance ledger. Export explicitly before leaving the conversation. Full prompts and receipts may contain document values, user text, application instructions and external command targets. Retaining every accepted turn and provider-reported history increases session memory use; there is no new automatic truncation threshold. Review exported data before sharing.

The small opt-in feedback collector remains distinct: it stores categories/codes and identifiers, not raw prompts, values or responses. Audit capture does not enable external feedback collection.

### Inspect and export

Enable Assistant diagnostics and expand the diagnostic panel. Each turn has its own disclosure, newest first, with the expression, status, provider, strategy, revision, communication/outcomes, request diagnostics and optional native transcript. Completed turns retain their details even after the prepared document snapshot is invalidated. Existing current-request diagnostics remain available independently for evaluation and live/preparation troubleshooting. Share transcript explicitly exports the conversation and retained records in original turn order. The `Codable` audit value can also be encoded by a custom host for an intentional local evaluation export. No application integration is required.

The audit is not the provider's hidden reasoning, chain of thought, generated schema or full network wire trace. Token counts are estimates or provider-reported metrics; unavailable values are not invented. Provider histories may include repeated earlier turns, and custom strategies may omit lower-level details. Diagnostic events and attempt traces are ordered within their respective sections; they are not a globally synchronized event stream. Active inferences may only expose partial working diagnostics until completion or interruption. A failed document detachment before an accepted request remains a presentation error, not an accepted audit turn.

## Evaluation checklist

1. Export successful and failed conversations using identical application inputs and strategy/configuration. Record provider/model version externally if not exposed by the backend.
2. Compare the instructions actually sent, hints and visible address projection, then the raw model choice and mapped decision. Do not mistake ranking for selection.
3. Inspect actual actor feedback, discovered facts, stopping thresholds and any repeated or corrected request. Attribute interpretation errors to the model, structural errors to the actor or integration, and instruction discrepancies to the strategy/adapter.
4. Compare authoritative evidence, staged differences, review and commit outcomes. Check that success was recorded after confirmation, not inferred from a model claim. Do not replay a mutation from audit data.
5. Keep current-request evaluation metrics separate from the retained journal. A scripted test establishes the actor contract; live model evaluation establishes observed comprehension for that model and configuration, not universal reliability.

See [Adaptive context](AdaptiveContext.md), [Instruction contract](InstructionContract.md), [Evaluation](Evaluation.md) and [External commands](ExternalCommands.md).
