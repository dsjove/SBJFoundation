# Architectural contract: semantic orchestration with a deterministic actor

> Architectural contract for the intended library. This is not a claim that these capabilities are currently implemented.

## Conversational translation

The LLM converses with the User according to application policy and communicates with an authoritative Information Source (the Schema Actor) when the User’s intent requires application information or execution. It speaks natural language with the User and a strict structural communication language with the Information Source. Both relationships support independent, bidirectional, multi-step dialogs, which may be interleaved or suspended and resumed across user turns.

The User is authoritative about intent, preferences and decisions. The Information Source is authoritative about declarations, runtime identities, values, constraints, calculations and execution outcomes. The LLM may initiate questions with either participant and must not substitute assumptions for available authoritative knowledge. The bridge facilitates exchanges without interpreting natural language or making semantic decisions. Multiple productive exchanges are normal, not failures.

The actor uses ordinary Swift structural types and existing SBJStructure and SBJLocalization facilities. Provider-specific guided generation (including Apple Foundation Models Generable and Guide) belongs at the provider/communication boundary. The actor is a logical participant, not a mandate to use the Swift actor concurrency construct. Partial key-path ranking is permitted only over explicit structural path components, not words extracted from free-form language.

The journal is observational. A communication strategy may explicitly project historical evidence into model context, with structural references revalidated by the actor when necessary. The journal does not infer intent, authorize execution or become a second source of application truth.

## Purpose

SBJStructuredAI is a conventional software participant in a conversation with a language model and a human. It is responsible for structural evidence and controlled operations, not for understanding the user's language. This document is normative for guided and autonomous reasoning, all providers, retrieval strategies, and future features.

The established related patterns are tool/function calling, deterministic workflow orchestration, semantic grounding and semantic parsing. Our descriptive name is **semantic orchestration with a deterministic actor**. It does not imply the Swift actor concurrency construct, an autonomous LLM agent, or a guarantee that an entire conversation is deterministic. The host's decisions are governed by explicit contracts given the same inputs and state; provider inference, embedding services, external effects and domain methods may vary.

## Responsibility boundaries

| Participant | Owns | Does not own |
| --- | --- | --- |
| Domain model and host | Business meaning, nomenclature, calculations, domain behavior, invariants, authorization policy, lifecycle and persistence | Provider-specific prompt workarounds |
| SBJLocalization and SBJStructure | Semantic metadata, structural declarations, typed access, addressing and invocation | Conversational intent |
| Deterministic actor (StructuredAI) | Structural discovery, declaration and identity enumeration, address resolution, typed validation, authorization, execution, evidence | Language understanding, semantic target selection or domain rules |
| Bridge (StructuredAI) | Provider adaptation, communication state, representation, context/resource management, optional delegation to AI services, audit | Language interpretation, semantic repair, authority over domain state |
| LLM | Linguistic intent, references, ambiguity in language, semantic selection, reasoning and natural language composition | Authority over state, permission, or claims of successful execution unsupported by results |
| Human | Requests, clarification and candidate confirmation when required by host policy | Internal addressing or provider protocol details |

## Normative rules

1. **Domain independence.** Production framework code must not contain business rules, hardcoded domain terms as behavioral triggers, domain-specific paths or assumptions about a model. Examples in documentation and test fixtures are permitted. Domain semantics arrive through structural metadata and host instructions. Reuse domain computations rather than reimplementing them in a framework. The LLM may perform ad hoc reasoning and arithmetic; authoritative reusable domain calculations belong to the domain.
2. **Property-first semantics.** Prefer stored or computed properties, including writable computed properties when assignment naturally expresses the behavior. Methods are for capabilities that genuinely need operation semantics or independent parameters. Nomenclature is localizable semantic description; existence of method nomenclature determines exposure, not authority. Swift `mutating` is not a complete side-effect or preview-safety contract.
3. **No handcrafted natural language processing.** Human expressions and free-form model concepts are opaque linguistic content. Neither the deterministic actor nor its bridge may tokenize, stem, normalize grammar or possessives, remove stop words, correct spelling, match phrases, extract entities, bind pronouns, classify intent, detect comparisons, or compute semantic relevance through handcrafted linguistic heuristics. This prohibition applies equally to retrieval, preprocessing, projection, recovery, provider adapters and experimental strategies; calling a result a hint does not create an exception. Semantic retrieval may delegate interpretation to a trained model or external semantic service; conventional mathematics on returned representations and deterministic ordering of returned scores are permitted. Service unavailability, failure, unsupported languages and Intel builds must lead to structural discovery or an explicit resource/capability limitation, never a linguistic fallback. A score is not identity, intent, authority or evidence.
4. **Equal semantic standing and preservation of addressing.** Preserve canonical declarations, wildcard templates, concrete addresses, model-selected declaration IDs and selectors, runtime identities, address realization, historical reference revalidation and ambiguity detection. Static and discovered keys have equal standing. A wildcard is an unresolved slot, not an identity. Keep static knowledge reusable and concrete addresses snapshot-bound. Optional model-powered retrieval may suggest either templates or concrete addresses; it may not force selection. Structural operations and discovery must work without retrieval. Do not remove established addressing or execution capabilities when replacing prohibited implementations.
5. **History supplies references, not interpretations.** Record previous selected and resolved addresses, operation and actual outcome. Offer valid historical addresses alongside newly discovered candidates regardless of phrasing. Preserve unavailable references explicitly as such when relevant; do not silently rebind them. The LLM chooses what a pronoun or follow-up refers to. Never choose a prior receiver just because a sentence matches a pattern. A selected concrete address can be converted mechanically to a declaration and selectors without further inference.
6. **Resolve after selection.** The host validates the selected address, current document identity/revision, exact keys, uniqueness, typed arguments, operation compatibility and structural constraints. Resolve a model-selected semantic title only through the documented resolver; preserve structural ambiguity. Clarification for an actually ambiguous selected address is appropriate. Similar names and incomplete retrieval are not grounds to auto-select a different object. Keys may disappear or be reused; only domain-provided stable identity can establish continuity across a rename or replacement. Positional indices are not persistent identities.
7. **Intent is independent of authority.** A well-formed interpretation of a forbidden operation remains a valid interpretation. Enforce permission at execution, not by instructing the model to reinterpret the request. Denial is a normal terminal outcome, not an inference failure. Check current revision and authorization at execution and again at commit as appropriate. Do not retry deterministic denials or rerun an operation on approval. No preview or copied receiver is automatically side-effect safe. Explicit host policy governs method invocation.
8. **Evidence and outcome are authoritative.** Record actual read results, candidate changes, committed state and denial separately from generated language. The LLM may explain or reason over evidence, but cannot turn a read into a successful edit or a proposed value into current state. Report transactional status using host-owned structured fields and presentation. A host may render the result of an explicitly selected read operation directly, provided that the response policy is part of the structured operation contract, not an inferred classification of the user's sentence. Do not claim that a correct typed read necessarily answers the user's intended question.
9. **Bounded communication, not semantic repair.** Distinguish productive discovery and evidence gathering from recoverable protocol failures, repeated no-progress requests, denials and terminal outcomes. All exchanges are subject to explicit resource and duration limits; productive discovery must not be treated as an error retry. The bridge may branch on typed decisions, actual results, explicit host policy and provider capabilities, never on inferred meaning of free-form language. Correct only demonstrable protocol or structural failures. Scope restrictions supplied by the application are distinct from retrieval hints.
10. **Provider independence and observability.** Preserve a common typed interpretation/execution contract across providers. Provider adapters own model schemas and token budgeting. Diagnostics should record the actual prompt, visible addresses, selected operation, resolved address, execution status and build identity. Provider-specific limitations are evaluation findings, not reasons to introduce domain or linguistic heuristics into the common host.

## Structural knowledge and communication

The actor possesses authoritative structural knowledge. The AI acquires that knowledge to interpret the human expression, reason about the domain and make a structured selection. Structural knowledge includes declarations, containment and other relationships exposed by the domain, types, nomenclature (names, aliases, descriptions), optionality, cardinality, constraints and capabilities. Runtime member identities and live values are separate, snapshot-bound information. Never invent a relation that the structural model does not expose.

## Initial schema and nomenclature disclosure

Initial schema disclosure is exclusively static, compile-time structural information. It must not depend on a live document instance. Leaf values, collection member names and identities, concrete instance addresses, counts, optional presence, active enum cases, calculated results and instance-specific constraints or permissions are runtime information and are supplied only in response to explicit structured requests. No provider, strategy, encoding or resource budget may enable unsolicited runtime snapshots. Previously requested evidence may be reused in dialog subject to appropriate revalidation.

Structural breadth and nomenclature detail are independent configuration dimensions. The resolved primary name is always the human-facing term: declared nonempty title or readable key. Canonical structural keys remain authoritative for addressing. DataDefinition supplies a dictionary of primary names and, by default, combined aliases; aliases, summary, description, structural hierarchy and static enum case names are independently configurable. Static enum case names are omitted by default and may be enabled independently; declared associated-value fields remain included. Initial vocabulary supports resolution rather than attempting exhaustive disclosure. Additional declared nomenclature is supplementary; its usefulness and cost vary with the LLM. Nomenclature policy applies only to declarations selected by the structural projection and cannot expand its scope. Undisclosed static information remains discoverable. Automatic disclosure prioritizes essential nomenclature over supplementary detail, preserves coherent navigation and reserves resources for dialogue. It never infers intent. Explicit complete disclosure must report a resource limitation rather than silently downgrade. The auditor records requested and effective policies, omissions and resource limitations.

The default initial schema policy is `.automatic`; the default nomenclature policy is `.essential`. See [Public API](PublicAPI.md) for the available choices. The bridge resolves automatic policies using available provider measurements and conservative independent byte ceilings.

The objective is sufficient structural understanding within provider resources: neither dumping an entire schema nor withholding as much as possible is an architectural goal. Provide a coherent foundational view when useful; allow the AI to request branches, type definitions, relationships, full nomenclature, and runtime members independently. Support partial and paginated results with explicit completeness and continuation. Type knowledge need not depend on live instances. Use existing declaration IDs, templates and selectors as the selection interface; knowledge acquisition complements those mechanisms rather than replacing them.

Projection (what is supplied), encoding (how it is represented), communication strategy (how exchanges occur), and provider (inference and resource capabilities) are independent concerns. The bridge may use explicit structural requests, state, deterministic ordering, provider token measurements, budgets, and optional AI-produced relevance scores to manage delivery. It must preserve viable navigation to retained candidates, explicitly requested knowledge and valid historical references, or report a limitation and supported continuation. A retained leaf must not strand an unresolved member behind an omitted collection. Native session retention and stateless reconstruction are provider/communication concerns. Measure tradeoffs instead of mandating one encoding or fixed schema size for every model.

## Boundary enforcement

| Input or activity | Owner and permitted treatment |
| --- | --- |
| Human expression, free-form model search concept, explanation | AI interprets; bridge transports or delegates unchanged, records and measures size; actor never interprets |
| Domain instructions, names, aliases and descriptions | Domain supplies; bridge/actor enumerate and encode as data; AI interprets |
| Explicit model-selected declaration ID, path, key, selector | Actor validates and resolves using documented structural rules; no fuzzy substitution |
| Typed arguments, pagination and scalar replacement | Bridge decodes documented wire contract; actor validates and parses explicit types; no inference of missing arguments |
| Model-produced semantic scores | Bridge may order, bound and project candidates; scores never confer authority |
| Operation result, proposal, denial, error | Actor supplies authoritative structured outcome; AI reasons over it; bridge may render an explicitly selected direct-result policy |
| Provider tokens, capacity, capabilities and session state | Bridge manages resources without linguistic interpretation |

Exact structural-key comparison, declared-title resolution, encoding/decoding, Unicode handling required by a documented identifier contract, syntax/size validation, protocol discriminators, and typed scalar parsing are not NLP. These permissions do not extend to interpreting a sentence as a selector. No free-form purpose or error message may be parsed to infer a different operation. Keep human text out of execution and structural resolution dependencies wherever practical; any unavoidable transport of text must be opaque. Prefer existing useful protocols and typed contracts; introduce new protocols only to solve a concrete technical problem, never as decorative markers.

## Required interaction workflow

The LLM is the semantic participant, not a classifier attached to the actor. It owns interpretation of the current expression in conversation, including references, uncertainty, choice of information, selection of operations and reasoning over results. The deterministic actor answers structured questions and carries out explicitly selected operations. It never repairs a semantic mistake by inferring a different intent.

1. The human expresses a question or desired action.
2. The LLM interprets it in context and determines what information or operation is required. The supplied nomenclature and optional statistical hints assist navigation; they do not constitute a multiple-choice test.
3. If structural information is missing, the LLM requests discovery or description from the actor. If human intent is uncertain, the LLM requests clarification from the human. These are different conditions.
4. The LLM selects the address, operation and arguments. The actor resolves and validates the structured request, enforces current authorization and returns authoritative evidence or a typed outcome.
5. The LLM uses that result to continue reasoning where supported, or presents the result under the selected presentation contract. A proposal, denial or failed execution must not be described as an applied operation.


### Automatic actor–LLM communication is normative

The strategy mediates a bounded, automatic exchange between two participants with different responsibilities. The actor is traditional deterministic software, not an additional interpreter of human language. The bridge supplies applicable workflow instructions; the actor supplies authoritative operation contracts, answers structural questions with nomenclature, types, identities and facts; provides optional, nonexclusive retrieval hints; reports authoritative operation results; reports actual protocol, resolution, validation and authorization errors; and provides actionable correction feedback for recoverable failures. The LLM determines which requests to make, interprets results and corrects its own decisions. A correction from the actor explains a demonstrable failure, not a guessed replacement intent. A semantically wrong but structurally valid request remains a model evaluation finding.

The bridge and communication strategy own provider context and generation budgets, retrieval bounds, attempt limits, cooperative deadlines, no-progress checks and explicit termination conditions. The actor owns structural page bounds and execution constraints. These thresholds control computational resources and recovery, not the meaning of the user's expression. Permission denials and non-recoverable outcomes are not invitations to keep retrying. Strategies may differ in which exchanges they support, but not in this responsibility boundary. In particular, host authorization is independent of model inference. Candidate confirmation is required when the host selects review; explicit automatic authorization is also supported.

### Communication auditing is part of observability

Retain host-visible exchanges by turn identity, including successful interactions and the later disposition of reviewed proposals. Keep the original human expression, instructions and delivered requests, facts and hints, decoded decisions, actor feedback, limits, evidence and actual execution or review outcomes distinct. Preserve the audit independently of model context and prepared document revisions; a successful commit must not erase its evidence. Never feed the entire audit journal automatically into inference or use it as execution authority. A communication strategy may deliberately project selected historical evidence into context, subject to actor revalidation. It records the interaction, not hidden model reasoning. Distinguish provider-reported history from actual host-visible submissions; acknowledge omissions. The intended journal supports explicit export; retention and disclosure are governed by host policy. See [Architecture](Architecture.md).

### Retrieval and context delivery

AI-delegated semantic matching is optional assistance in the architectural sense: correctness of structural operations and the discovery protocol must not depend on a score or on automatic hints being present. An empty or poor ranking must not prevent structural discovery. No score scale or threshold has semantic authority. Prefer nomenclature and explicit model-requested structural discovery over adding host-side language rules. Resource bounds may limit delivery, but must not be represented as semantic restrictions.

Retained current historical addresses are reference data, independently eligible for selection regardless of the current wording or retrieval rank. Projection and provider budgeting must preserve access to them, including during recovery. Under a finite budget, preserve selectable references before redundant hints and unrelated expansions; if all cannot fit, make the limitation explicit and provide a supported way to obtain the omitted reference or report the context limitation. Do not silently treat an omitted row as an unavailable live member. This policy is independent of pronoun detection and does not select a historical target. Recovery feedback describes actual protocol or structural failures, not guesses about intended meaning.

### Instruction contract

All provider-facing reasoning workflows must communicate the same responsibility boundary. Explain the actor interaction before operation-specific syntax: the LLM interprets the human, uses history, asks the actor for missing structural knowledge, chooses a structured request and bases state claims on returned evidence. Explain that ranking is advisory and incomplete, and distinguish human clarification from actor discovery. Provider schemas and specialized member or replacement extraction must not contradict that contract. Full and reduced context representations must preserve it. The concrete mechanisms and limits may differ by strategy; do not promise capabilities that a strategy lacks.

Use an ordered workflow rather than accumulating prohibitions. For each supported operation specify its purpose, address, required and unused arguments, and the result or continuation it produces. Explicitly explain proposal, invariant validation, host authorization (including human confirmation when required) and commit as separate events. Keep provider-generated schemas consistent with those instructions. The actor may report incompatible structured arguments or other actual protocol failures for bounded correction, without inferring the intended replacement operation. Review the instruction set before adding semantic recovery mechanisms. See [Instruction contract](InstructionContract.md).

A valid but semantically incorrect LLM selection is a model evaluation finding, not a protocol error. Missing required structural information, contradictory workflow instructions or a mechanically incorrect actor result are framework findings.

## Design review checklist

- Could the feature run against an unrelated structured model with no production changes?
- Does any deterministic production component inspect free-form words, grammar, spelling, or phrasing to infer meaning or relevance? If so, reject the change even if it only supplies hints.
- Are existing declaration IDs, wildcard selectors, concrete addresses, ambiguity handling, reference revalidation and transactional behavior preserved?
- Can the AI obtain schema relationships and nomenclature progressively without an entire schema dump or an AI retrieval service?
- Are successful discovery and error recovery separately bounded?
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

## SwiftUI dependencies

Application-defined values, configuration, state, vocabulary, services and dependencies must be supplied explicitly through initializers or bindings. Do not introduce custom `EnvironmentKey`, `@Entry`, `@EnvironmentObject`, environment injection or `@Environment` reads of our own values when explicit initialization is practical. Do not depend on an ancestor's implicit setup or on propagation across platform/adaptive presentation boundaries. Framework-owned environment information/actions (such as `dismiss`, accessibility or color scheme) remain legitimate. Any exception requires a concrete technical justification. Internal designated initializers should not add convenience defaults that obscure required dependencies; public convenience entry points may supply documented defaults. This is a maintainability and platform-correctness requirement, not a styling preference.

## Consumer API discipline

Expose only intentional application, presentation, provider, strategy and evaluation contracts. Configuration and presentation policy are immutable after construction; keep mutable session state private or explicitly controlled. Use consistent terminology for language models and structured document content. Presentation metadata supplies titles, descriptions, symbols and accessibility semantics without carrying execution authority. A device command is not a document edit: never allow candidate evaluation to produce external side effects.

### Document access and accountable mutation

The content owner supplies live structural content and accepts a host-authorized replacement through a single adaptor. Storage, saving, document lifecycle and presentation are outside StructuredAI. Read-only access is explicit; structural writability, host editing authority and commit capability are distinct. Both strategies expose operation requests independently of authority. The host selects prohibited, candidate-bound review, or explicit automatic authorization. An application-defined policy may inspect the exact candidate evidence. The original expression is never confirmation. Candidate isolation, domain invariant checks before review and again before commit, stale-state checks, and exact candidate commit are mandatory. The adaptor atomically accepts or rejects the approved replacement without suspension. A storage error after acceptance belongs to the application and is not an AI mutation outcome. No legacy interfaces are part of this contract.

The document adaptor is the only document integration boundary. The application treats a host-authorized replacement like an ordinary editor change. Confirmation controls, pending proposals and their validity are owned by StructuredAI, not the application document, workspace or editor host. Proactive synchronization is optional; stale-content rejection is required at commit.

## Optional instance access

A metatype is sufficient for a static Information Source. Instance access is optional and never implied by static metadata. In type-only operation, the communication layer must omit all runtime tooling and corresponding usage guidance; no value retrieval, runtime selection, calculation, mutation or command dispatch is permitted. The existence of a declared operation is not authorization or proof of runtime availability. A live host with an unavailable document cannot grant access to nonexistent state.

### Capability and session compatibility

Determine connected capabilities once for a communication configuration, intersecting implemented support with host access; instructions and tool registration must agree. Recheck authorization and document availability at execution. Session compatibility covers registration, instructions, catalog identity and initial context identity, not live revision alone. Restore completed conversational history deliberately; never replay uncertain turns or the audit journal. Use physically projected declarations for model-facing disclosure. Structural evidence size is not a model-token measurement.

### Encoding boundary

Encode only explicitly projected static knowledge and requested typed evidence. Keep literal strings, exact integer/decimal values, canonical addresses, overload identities, pagination and failure distinctions intact. Consolidate anchors only for exactly equivalent emitted subtrees. Encoding guidance is owned by its representation strategy and supplied only when relevant capabilities are connected. An encoded byte limit is not a provider token budget; never silently truncate a complete payload or substitute a different encoding strategy.

### Tuning a communication relationship

Provider independence preserves common semantics, not a lowest-common-denominator implementation. Model capabilities, application domain and schema complexity jointly determine effective communication. Evaluate combinations of instruction composition, examples, schema projection, nomenclature, representation, guided/autonomous strategy, provider-native generation, context and recovery independently. Start with native communication capabilities for models optimized for them (including FoundationModels tools for Apple models); alternatives are independently selectable and evaluated when they offer an advantage; keep the canonical structural contract, identity, validation and authorization invariant. No model-specific profile or schema size is presumed optimal without live evaluation.

## Asymmetric communication representations

Communication representation is selected independently in each direction. The production Apple baseline is native tool communication with typed `@Generable` and `@Guide` arguments. The Schema Actor returns projected authoritative evidence in YAML without anchors by default. Neither language needs to mirror the other. Both translate to and from the provider-independent typed structural contract, which preserves canonical identities, authorization and exact execution. The User speaks or writes natural language; speech capture produces draft text, not executable operations.

```mermaid
flowchart TD
    U[User] <-->|Natural language: speech or text| L[LLM: interpretation and reasoning]
    L -->|Apple native Tool: Generable and Guide| A[Schema Actor: deterministic structure, no language work]
    A -->|Projected YAML evidence, no anchors by default| L
    A <-->|Typed validated access| M[Application memory: exact resolved values]
```

The LLM handles linguistic interpretation and asks the User for clarification when needed. The Schema Actor ranks exact partial paths using disclosed primary names or canonical keys, reports unrecognized components, and exposes only declared structural metadata. It does not rank natural-language meanings. The production acceptance environment is the Character application using Apple's native technology, including voice-driven authorized reads and mutations. Strategy boundaries permit tuning for other model, domain and schema combinations without changing these invariants.

## Model-facing addressing design

The preferred structural communication contract uses one ordered path vocabulary: declared primary names (title or readable key) and literal runtime member names. Static aliases and enum terms help the LLM interpret the User; they are not alternate execution addresses. This is an intended model-facing contract, not a claim that the existing ID/selector adapter has been replaced. Internal declaration IDs, identities, indexes and typed paths may remain wherever needed to implement exact addressing and revision safety.

Resolution owns the entire address negotiation. The LLM supplies approximate keys in owner-to-owned (possessive) order, preferring DataDefinition titles and including runtime names that need not appear in DataDefinition. The actor performs bounded deterministic structural matching, including case-insensitive key comparisons in resolve only, and may enumerate relevant collection members when a key is unknown or unmatched. Coverage precedes relative-order and terminal-match weighting; incorrect order reduces rank rather than disqualifying matches. Structural depth, distance between keys, omitted intermediate components and collection expansion are not negative evidence. It returns ranked paths, unmatched and unrecognized occurrences, and actual structural alternatives, distinguishing candidates from exact usable paths. Grouped scalar, sequence and dependent-branch components share common prefixes/suffixes without introducing fictitious combinations; completeness of enumeration is separate from the addressability of disclosed paths. Rank is structural, not linguistic; the actor never corrects spelling, translates aliases or interprets natural language. The LLM interprets evidence, revises its request, and may clarify intent with the User. Repeat until an exact path is selected or the request cannot be resolved safely.

Describe, read and write accept only a fully resolved ordered path. They traverse and validate it strictly, with no searching, ranking, implicit collection expansion, name correction or ambiguity resolution. Duplicate titles, typed dictionary keys, optional and enum payload steps and stale addresses must be handled unambiguously or rejected; an exact-looking path is not authorization. Host review and execution guarantees remain unchanged. Describe returns nomenclature and immediate child keys, not current property values or recursively expanded descendants. Resolve alone accepts approximate keys. The empty exact path denotes the connected root. The four-operation contract is implemented at the typed actor boundary and available for native registration measurement only. The registration experiment also includes a non-executing Search tool with an exact scope and opaque criteria; it grants no capability and performs no matching. Navigation reuses catalog primary names and collection semantic titles, preserves optional transparency and enum case ownership, and rejects duplicate names without inventing alternative selectors. Native dispatch and capability-dependent registration are pending; the existing executable provider adapter remains available.

The ordered-path actor implements structural ranking and exact execution separately. Coverage precedes relative-order and endpoint weighting; capitalization, depth, intervening keys and collection expansion are neutral. Group actual collection branches without inventing cross-owner combinations. Preserve bounded current-revision path evidence; after a revision change, require fresh evidence rather than treating a reused name as continuity. Write assignments reuse detached candidates, host policy, invariant checks and host-owned review/commit. An unverified invoked commit is indeterminate and must not be replayed.

The Information Source should describe domain meaning, ownership, cardinality, reference capabilities and permitted operations rather than require Users or the LLM to understand Swift storage types. A human-facing semantic type is nomenclature, not a Swift type identifier, instance identity, address or permission. Runtime semantic names need not be unique. Semantic selection is distinct from deterministic structural key resolution; do not infer meaning from criteria in the actor.
