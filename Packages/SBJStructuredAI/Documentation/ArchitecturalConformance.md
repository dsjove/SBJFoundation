# Architectural conformance

The normative contract is [Design principles](DesignPrinciples.md). StructuredAI is a deterministic participant in a typed conversational protocol, not a natural-language interpreter.

| Area | Implementation contract |
| --- | --- |
| Retrieval | Shared lexical/hybrid ranking of declaration and realized address candidates; approximate similarity is a retrieval signal only. |
| Interpretation | Provider selects action, numbered address, unresolved selectors, arguments and response mode. No English command grammar or pronoun binding in common orchestration. |
| History | Every retained address is revalidated independently of the expression; current, unavailable and positional references are distinguished. |
| Resolution | Bound keys are mapped mechanically and checked against the snapshot. Exact selected keys cannot be replaced by semantic display names. |
| Authority | Intent is independent of permission; denied operations terminate without staging or retrying. |
| Evidence | Host execution results and generated explanations are distinct. Generated text cannot establish an applied change. |
| Diagnostics | Build identity, candidate addresses, provider input, selected operation and execution outcome are observable. |

## Implementation boundaries

`SBJAIGuidedConversation` stores structured reference history. `SBJAIRuntimeMemberIndex` discovers and realizes candidate keys and checks historical availability. `SBJAIGuidedInterpretation` exposes independent selectable rows and maps selections to typed decisions; `SBJAIGuidedExecution` resolves and executes them. Neither retrieval scores nor sentence patterns impose intent restrictions. Provider adapters own inference and representation budgeting. Domain rules remain in the application.

The host does not certify that a structurally valid selection matches a human's intended meaning. A provider can select the wrong candidate or compose an incorrect explanation. The actual execution result remains authoritative. Bounded retrieval and provider context may omit relevant addresses; the provider can request additional discovery. Approximate matching is not translation, and embeddings have provider-specific language coverage. Historical keys establish address availability, not object continuity after deletion/recreation; ordinal positions cannot establish stable identity. No inference of mutability or side-effect safety is made from nomenclature.

## Verification

The contract is checked by scripted interpretation and execution tests, including distinct concrete rows, equal static/runtime retrieval, historical availability, structurally valid alternative selections, exact-key resolution and terminal authorization denial. These tests assess host behavior, not natural language comprehension. Swift source syntax and focused strict-concurrency harness checks are available without Apple SDKs; full Xcode regression and live-model evaluation are separate requirements. See [Evaluation](Evaluation.md).
