# Architectural contract: semantic orchestration with a deterministic actor

## Purpose

SBJStructuredAI is a conventional software participant in a conversation with a language model and a human. It is responsible for structural evidence and controlled operations, not for understanding the user's language. This document is normative for guided and autonomous reasoning, all providers, retrieval strategies, and future features.

The established related patterns are tool/function calling, deterministic workflow orchestration, semantic grounding and semantic parsing. Our descriptive name is **semantic orchestration with a deterministic actor**. It does not imply the Swift actor concurrency construct, an autonomous LLM agent, or a guarantee that an entire conversation is deterministic. The host's decisions are governed by explicit contracts given the same inputs and state; provider inference, embedding services, external effects and domain methods may vary.

## Responsibility boundaries

| Participant | Owns | Does not own |
| --- | --- | --- |
| Domain model and host | Business meaning, nomenclature, calculations, domain behavior, invariants, authorization policy, lifecycle and persistence | Provider-specific prompt workarounds |
| SBJLocalization and SBJStructure | Semantic metadata, structural declarations, typed access, addressing and invocation | Conversational intent |
| StructuredAI | Discovery, retrieval, projection, reference records, protocol validation, resolution, authorization enforcement, execution, evidence, orchestration | Language understanding or domain rules |
| LLM | Linguistic intent, references, ambiguity in language, semantic selection, reasoning and natural language composition | Authority over state, permission, or claims of successful execution unsupported by results |
| Human | Requests, clarification and mandatory confirmation of AI-requested mutations | Internal addressing or provider protocol details |

## Normative rules

1. **Domain independence.** Production framework code must not contain business rules, hardcoded domain terms as behavioral triggers, domain-specific paths or assumptions about a model. Examples in documentation and test fixtures are permitted. Domain semantics arrive through structural metadata and host instructions. Reuse domain computations rather than reimplementing them in a framework. The LLM may perform ad hoc reasoning and arithmetic; authoritative reusable domain calculations belong to the domain.
2. **Property-first semantics.** Prefer stored or computed properties, including writable computed properties when assignment naturally expresses the behavior. Methods are for capabilities that genuinely need operation semantics or independent parameters. Nomenclature is localizable semantic description; existence of method nomenclature determines exposure, not authority. Swift `mutating` is not a complete side-effect or preview-safety contract.
3. **Retrieval is not interpretation.** Normalization, tokenization, phrase similarity, edit distance, embedding scores and ranking are permitted retrieval strategies, with documented language and resource limits. They produce candidates, not conclusions about user intention. A retrieval score must not become authorization, proof of identity, an inferred action, a forced target, or a reason to reject an otherwise structurally valid interpretation. No conversational phrase grammars, intent regexes, verb lists, pronoun binding, comparison detection or typo-specific rules in host orchestration. Provider prompts may explain the structured protocol and delegate linguistic decisions to the LLM; do not hardwire English utterance templates into execution policy.
4. **Equal semantic standing.** Static and discovered keys contribute to the same semantic address space. Ranking must not penalize a key for its origin. A wildcard is an unresolved slot, not an identity. Distinguish relevance from address completeness. Keep static metadata reusable and dynamic address realization bounded and snapshot-bound. Language-dependent retrieval components must remain replaceable; non-English input is not grounds to suppress language-independent structural evidence.
5. **History supplies references, not interpretations.** Record previous selected and resolved addresses, operation and actual outcome. Offer valid historical addresses alongside newly discovered candidates regardless of phrasing. Preserve unavailable references explicitly as such when relevant; do not silently rebind them. The LLM chooses what a pronoun or follow-up refers to. Never choose a prior receiver just because a sentence matches a pattern. A selected concrete address can be converted mechanically to a declaration and selectors without further inference.
6. **Resolve after selection.** The host validates the selected address, current document identity/revision, exact keys, uniqueness, typed arguments, operation compatibility and structural constraints. Resolve a model-selected semantic title only through the documented resolver; preserve structural ambiguity. Clarification for an actually ambiguous selected address is appropriate. Similar names and incomplete retrieval are not grounds to auto-select a different object. Keys may disappear or be reused; only domain-provided stable identity can establish continuity across a rename or replacement. Positional indices are not persistent identities.
7. **Intent is independent of authority.** A well-formed interpretation of a forbidden operation remains a valid interpretation. Enforce permission at execution, not by instructing the model to reinterpret the request. Denial is a normal terminal outcome, not an inference failure. Check current revision and authorization at execution and again at commit as appropriate. Do not retry deterministic denials or rerun an operation on approval. No preview or copied receiver is automatically side-effect safe. Explicit host policy governs method invocation.
8. **Evidence and outcome are authoritative.** Record actual read results, candidate changes, committed state and denial separately from generated language. The LLM may explain or reason over evidence, but cannot turn a read into a successful edit or a proposed value into current state. Report transactional status using host-owned structured fields and presentation. A host may render the result of an explicitly selected read operation directly, provided that the response policy is part of the structured operation contract, not an inferred classification of the user's sentence. Do not claim that a correct typed read necessarily answers the user's intended question.
9. **Bounded orchestration.** Retry only recoverable protocol or resolution failures with informative feedback. Limit context, attempts, resource use and duration. The host may branch on typed decisions, actual execution outcomes and documented capabilities; it must not branch on a guessed meaning of free-form user language. Keep scope restrictions supplied explicitly by the application distinct from retrieval hints.
10. **Provider independence and observability.** Preserve a common typed interpretation/execution contract across providers. Provider adapters own model schemas and token budgeting. Diagnostics should record the actual prompt, visible addresses, selected operation, resolved address, execution status and build identity. Provider-specific limitations are evaluation findings, not reasons to introduce domain or linguistic heuristics into the common host.

## Required interaction workflow

The LLM is the semantic participant, not a classifier attached to the actor. It owns interpretation of the current expression in conversation, including references, uncertainty, choice of information, selection of operations and reasoning over results. The deterministic actor answers structured questions and carries out explicitly selected operations. It never repairs a semantic mistake by inferring a different intent.

1. The human expresses a question or desired action.
2. The LLM interprets it in context and determines what information or operation is required. The supplied nomenclature and optional statistical hints assist navigation; they do not constitute a multiple-choice test.
3. If structural information is missing, the LLM requests discovery or description from the actor. If human intent is uncertain, the LLM requests clarification from the human. These are different conditions.
4. The LLM selects the address, operation and arguments. The actor resolves and validates the structured request, enforces current authorization and returns authoritative evidence or a typed outcome.
5. The LLM uses that result to continue reasoning where supported, or presents the result under the selected presentation contract. A proposal, denial or failed execution must not be described as an applied operation.


### Automatic actor–LLM communication is normative

The strategy mediates a bounded, automatic exchange between two participants with different responsibilities. The actor is traditional deterministic software, not an additional interpreter of human language. It supplies applicable workflow instructions and operation contracts; answers structural questions with nomenclature, types, identities and facts; provides optional, nonexclusive retrieval hints; reports authoritative operation results; reports actual protocol, resolution, validation and authorization errors; and provides actionable correction feedback for recoverable failures. The LLM determines which requests to make, interprets results and corrects its own decisions. A correction from the actor explains a demonstrable failure, not a guessed replacement intent. A semantically wrong but structurally valid request remains a model evaluation finding.

The actor also owns limits: provider context and generation budgets, page and retrieval bounds, attempt limits, cooperative deadlines, no-progress checks and explicit termination conditions. These thresholds control computational resources and recovery, not the meaning of the user's expression. Permission denials and non-recoverable outcomes are not invitations to keep retrying. Strategies may differ in which exchanges they support, but not in this responsibility boundary. In particular, human review is independent of model inference, and confirmation of actual deterministic differences is required for every AI-requested mutation.

### Communication auditing is part of observability

Retain host-visible exchanges by turn identity, including successful interactions and the later disposition of reviewed proposals. Keep the original human expression, instructions and delivered requests, facts and hints, decoded decisions, actor feedback, limits, evidence and actual execution or review outcomes distinct. Preserve the audit independently of model context and prepared document revisions; a successful commit must not erase its evidence. Never feed the audit journal back into inference or use it to change execution decisions. It records the interaction, not hidden model reasoning. Distinguish provider-reported history from actual host-visible submissions; acknowledge omissions. The current implementation is local and session-scoped, with explicit export. See [Communication and auditing](CommunicationAudit.md).

### Retrieval and context delivery

Statistical matching is optional assistance in the architectural sense: correctness of structural operations and the discovery protocol must not depend on a score or on automatic hints being present. An empty or poor ranking must not prevent structural discovery. No score scale or threshold has semantic authority. Prefer nomenclature and explicit model-requested structural discovery over adding host-side language rules. Resource bounds may limit delivery, but must not be represented as semantic restrictions.

Retained current historical addresses are reference data, independently eligible for selection regardless of the current wording or retrieval rank. Projection and provider budgeting must preserve access to them, including during recovery. Under a finite budget, preserve selectable references before redundant hints and unrelated expansions; if all cannot fit, make the limitation explicit and provide a supported way to obtain the omitted reference or report the context limitation. Do not silently treat an omitted row as an unavailable live member. This policy is independent of pronoun detection and does not select a historical target. Recovery feedback describes actual protocol or structural failures, not guesses about intended meaning.

### Instruction contract

All provider-facing reasoning workflows must communicate the same responsibility boundary. Explain the actor interaction before operation-specific syntax: the LLM interprets the human, uses history, asks the actor for missing structural knowledge, chooses a structured request and bases state claims on returned evidence. Explain that ranking is advisory and incomplete, and distinguish human clarification from actor discovery. Provider schemas and specialized member or replacement extraction must not contradict that contract. Full and reduced context representations must preserve it. The concrete mechanisms and limits may differ by strategy; do not promise capabilities that a strategy lacks.

Use an ordered workflow rather than accumulating prohibitions. For each supported operation specify its purpose, address, required and unused arguments, and the result or continuation it produces. Explicitly explain proposal, invariant validation, human confirmation and commit as separate events. Keep provider-generated schemas consistent with those instructions. The actor may report incompatible structured arguments or other actual protocol failures for bounded correction, without inferring the intended replacement operation. Review the instruction set before adding semantic recovery mechanisms. See [Instruction contract and review](InstructionContract.md).

A valid but semantically incorrect LLM selection is a model evaluation finding, not a protocol error. Missing required structural information, contradictory workflow instructions or a mechanically incorrect actor result are framework findings. See [Adherence review](AdherenceReview.md) for the current implementation audit; this contract describes required behavior, not a claim that every implementation already conforms.

## Design review checklist

- Could the feature run against an unrelated structured model with no production changes?
- Does text matching only alter relevance, or does it decide the user's meaning?
- Is every execution constraint derived from host policy, explicit structured intent, current structure or typed domain contracts?
- Are history, candidate addresses, evidence and transaction outcomes distinguished?
- Are ambiguities, partial enumeration and stale addresses handled without substitution?
- Does the test verify the generic contract independently of a particular English sentence or model's behavior?
- Does the LLM receive a coherent workflow in every instruction representation and specialized generation stage?
- Can discovery proceed without automatic statistical hints? Are retained historical references still selectable after budgeting and recovery?
- Does documentation describe current behavior separately from intended architecture?
- Can a reviewer reconstruct the host-visible communication and actual outcome after a successful commit, as well as after failure or cancellation? Are audit records independent of model history and authority?

## Related literature

- Anthropic, [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents): software-defined workflows versus model-directed agents.
- Microsoft, [Function calling with chat completion](https://learn.microsoft.com/en-us/semantic-kernel/concepts/ai-services/chat-completion/function-calling): structured requests and host-executed functions.
- Microsoft, [Plugins in Semantic Kernel](https://learn.microsoft.com/en-us/semantic-kernel/ai-orchestration/chatgpt-plugins): semantic descriptions of native functions.

These are related patterns, not claims that StructuredAI implements those frameworks or that our descriptive name is a standard term.

The selectable address is the unit of interpretation. A numbered row maps mechanically to its declaration and bound selectors; the host does not infer additional semantic bindings. A direct result is rendered from execution when the provider selects that presentation mode. Composed explanations remain distinct from the host execution result.

## Consumer API discipline

Expose only intentional application, presentation, provider, strategy and evaluation contracts. Configuration and presentation policy are immutable after construction; keep mutable session state private or explicitly controlled. Use consistent terminology for language models and structured document content. Presentation metadata supplies titles, descriptions, symbols and accessibility semantics without carrying execution authority. A device command is not a document edit: never allow candidate evaluation to produce external side effects.

### Document access and accountable mutation

The content owner supplies live structural content and accepts a confirmed replacement through a single adaptor. Storage, saving, document lifecycle and presentation are outside StructuredAI. Read-only access is explicit; structural writability, host editing authority and commit capability are distinct. Both strategies expose operation requests independently of authority. Every AI-requested mutation requires explicit human confirmation of the actual deterministic differences; the original expression is never confirmation. Candidate isolation, domain invariant checks before review and again before commit, stale-state checks, and exact candidate commit are mandatory. The adaptor atomically accepts or rejects the approved replacement without suspension. A storage error after acceptance belongs to the application and is not an AI mutation outcome. No legacy interfaces are part of this contract.

The document adaptor is the only document integration boundary. The application treats a confirmed replacement like an ordinary editor change. Confirmation controls, pending proposals and their validity are owned by StructuredAI, not the application document, workspace or editor host. Proactive synchronization is optional; stale-content rejection is required at commit.
