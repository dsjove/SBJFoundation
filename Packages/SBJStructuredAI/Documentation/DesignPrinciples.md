# Architectural contract: semantic orchestration with a deterministic actor

## Purpose

SBJStructuredAI is a conventional software participant in a conversation with a language model and a human. It is responsible for structural evidence and controlled operations, not for understanding the user's language. This document is normative for guided and autonomous reasoning, all providers, retrieval strategies, and future features. Existing exceptions are tracked in [Architectural conformance audit](ArchitecturalConformance.md); their existence is not precedent.

The established related patterns are tool/function calling, deterministic workflow orchestration, semantic grounding and semantic parsing. Our descriptive name is **semantic orchestration with a deterministic actor**. It does not imply the Swift actor concurrency construct, an autonomous LLM agent, or a guarantee that an entire conversation is deterministic. The host's decisions are governed by explicit contracts given the same inputs and state; provider inference, embedding services, external effects and domain methods may vary.

## Responsibility boundaries

| Participant | Owns | Does not own |
| --- | --- | --- |
| Domain model and host | Business meaning, nomenclature, calculations, domain behavior, invariants, authorization policy, lifecycle and persistence | Provider-specific prompt workarounds |
| SBJLocalization and SBJStructure | Semantic metadata, structural declarations, typed access, addressing and invocation | Conversational intent |
| StructuredAI | Discovery, retrieval, projection, reference records, protocol validation, resolution, authorization enforcement, execution, evidence, orchestration | Language understanding or domain rules |
| LLM | Linguistic intent, references, ambiguity in language, semantic selection, reasoning and natural language composition | Authority over state, permission, or claims of successful execution unsupported by results |
| Human | Requests, clarification and approval where required | Internal addressing or provider protocol details |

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

## Design review checklist

- Could the feature run against an unrelated structured model with no production changes?
- Does text matching only alter relevance, or does it decide the user's meaning?
- Is every execution constraint derived from host policy, explicit structured intent, current structure or typed domain contracts?
- Are history, candidate addresses, evidence and transaction outcomes distinguished?
- Are ambiguities, partial enumeration and stale addresses handled without substitution?
- Does the test verify the generic contract independently of a particular English sentence or model's behavior?
- Does documentation describe current behavior separately from intended architecture?

## Related literature

- Anthropic, [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents): software-defined workflows versus model-directed agents.
- Microsoft, [Function calling with chat completion](https://learn.microsoft.com/en-us/semantic-kernel/concepts/ai-services/chat-completion/function-calling): structured requests and host-executed functions.
- Microsoft, [Plugins in Semantic Kernel](https://learn.microsoft.com/en-us/semantic-kernel/ai-orchestration/chatgpt-plugins): semantic descriptions of native functions.

These are related patterns, not claims that StructuredAI implements those frameworks or that our descriptive name is a standard term.

The selectable address is the unit of interpretation. A numbered row maps mechanically to its declaration and bound selectors; the host does not infer additional semantic bindings. A direct result is rendered from execution when the provider selects that presentation mode. Composed explanations remain distinct from the host execution result.

## Consumer API discipline

Expose only intentional application, presentation, provider, strategy and evaluation contracts. Configuration and presentation policy are immutable after construction; keep mutable session state private or explicitly controlled. Use consistent terminology for language models and structured document content. Presentation metadata supplies titles, descriptions, symbols and accessibility semantics without carrying execution authority. A device command is not a document edit: never allow candidate evaluation to produce external side effects. See [Production readiness](ProductionReadiness.md) for release risks and integration guidance.
