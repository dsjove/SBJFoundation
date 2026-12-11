# Context management and diagnostics

The normative [Design principles](DesignPrinciples.md) govern this implementation.

The application's complete domain instructions remain at the front of both full and reduced session instructions. Structural encoding, semantic matching and inference providers are independently selected. External providers are independent of native hardware support.

## Autonomous context selection

When instruction, tool and capacity metrics are available, the coordinator first measures the complete configured representation. It prefers leaving 40% of reported capacity for contexts up to 4096 tokens, otherwise 25% for prompts, history, tool results and generation. If the complete representation would consume that reserve, it measures partial root outlines of up to 24, 12, 6 and zero immediate paths. The outline is deliberately marked partial, and no document snapshot is attached in this mode even if the encoding requests one. The original domain is never shortened. The existing tool contracts and mutation approval apply in either mode. If the preferred reserve is impossible, the coordinator accepts a minimal context (or a full context that fits) with positive headroom and diagnoses the limitation. If neither fits, it reports a preflight error. For unknown provider metrics, the full context remains the default, with first-turn context recovery available. The reserve is a heuristic, not a guarantee of inference capacity.

The original expression remains unchanged. The configured matching strategy searches static and realized current addresses regardless of input language. At most three candidates scoring at least 0.55 are appended as unverified, nonexclusive hints within 1536 UTF-8 bytes and, when measurable, one-sixteenth of context capacity. Strategy failures fall back to lexical retrieval. Embedding language coverage is provider-specific; a model can request additional discovery in its chosen vocabulary. No retrieval hint establishes intent or a live value.

The following read-only tools work with Apple native tool calling and the portable JSON provider API:

- `discoverStructure(keyPath: [String], offset: Int)`: use `[]` and offset 0 to start. Follow exact returned declaration templates, including `*` member placeholders. It returns immediate child paths, aliases, a short description when available, kind, optional depth, writability and member positions. It can inspect declared children of an empty collection. The existing model-facing projection is used; no new traversal or mutation implementation is introduced.
- `findMembers(keyPath: [String], query: String, offset: Int)`: pass an addressable live collection path; match case- and diacritic-insensitively by substring of semantic title or existing key. An empty query pages all addressable members. Results retain existing selectors and ambiguity, and the `unaddressable` count reports all collection members without addressable unique keys. A named optional with a noncollection value uses existing readKeys support; optional wrappers containing collections retain the existing transparent wire semantics.

Both tools return compact JSON pages with `items`, `total` (matching addressable members or immediate declarations) and an optional zero-based `nextOffset`. They return up to 20 items, 4096 UTF-8 bytes and, when measurable, one-twentieth of context capacity in tokens. If a single item cannot fit, the tool reports an error. These bounds limit model context, not the cost of constructing the existing immutable runtime snapshot or enumerating its keys. Use the returned keys unchanged. Other read and mutation tools retain their selected encoding and existing contracts.

A context error permits at most one retry, never after a staged mutation. Existing conversation recovery condenses eligible completed history, preserving provider-native instructions; retry omits automatic retrieval hints. On the first turn with no completed history, a fresh session can use the minimal root-discovery instructions and original question. A cancelled, stale or already-mutating session is not reused. Diagnostics record the delivery mode, retrieval candidates, detected language, prompt token estimates and recovery. `printInstructions` prints installed instructions when available; before installation it prints the complete candidate.

## Limitations

The schema projection rejects recursive types when the declaration catalog is truncated; nested optional layers are not all individually selectable using existing wire paths. Paged member discovery operates on the frozen snapshot and may enumerate a collection to calculate matches. Sets with duplicate names may be unaddressable without a unique existing content selector. The provider-owned transcript is not measured or rewritten to switch context representations midway through a conversation. Translation and multilingual embeddings remain possible extensions, not included here. Ranking thresholds, page sizes and reserve policy are heuristics; evaluate them on representative documents.

## Guided context and request diagnostics

Guided reasoning constructs numbered candidate rows rather than installing native tools. Revalidated historical addresses and fresh ranked addresses receive priority alongside independent structural alternatives. Every realized address has its own selectable row; unresolved wildcard slots remain explicit. The Apple adapter budgets the projection, preserving domain and original expression; its preflight targets half the reported capacity for interpretation and three quarters for synthesis. These are estimates, not exact total token consumption. A projection is a context budget, not a semantic scope. The model can request further discovery. Historical reference availability is supplied regardless of phrasing; the model interprets conversational references. Fresh-read synthesis receives only current evidence and reference-only history, excluding prior answers, evidence and generated purposes. Bounded member metadata and nomenclature excerpts share the context budget. See [Semantic retrieval](SemanticRetrieval.md) and [Architecture](Architecture.md).

The guided coordinator retains the latest request's diagnostic trace in the existing `frameworkDiagnostics` and explicit conversation export. It records retrieval strategy/fallback and ordered candidate scores, the host declaration projection before provider budgeting, mapped decisions and validation, and the existing execution outcome. The Apple adapter additionally records the exact host-visible instruction and prompt strings submitted to each interpretation, member-extraction, optional replacement-extraction and synthesis call, the post-budget projection size, available token counts, generation duration/error, and raw decoded interpretation/member fields. These are not the provider's hidden generation schema or internal reasoning. Custom strategies have host-level diagnostics; they are not claimed to have submitted an Apple prompt.

The trace is scoped to one request. A normal completion publishes it, a stop freezes the available trace, a new request replaces it, and document/session invalidation clears it. It does not modify retrieval, generation instructions, validation or mutation policy. Full prompts may include document evidence, runtime member identities, application domain instructions and retained conversation data; inspect shared exports before distributing them. The guided instruction preview remains a preview, not a record of an actual provider call. To compare fields such as alternative hit-point declarations, inspect the ordered candidate scores, host projection paths, actual numbered declaration rows and decoded selected ID in the trace.

## Troubleshooting a wrong answer

| Observation | What to inspect |
| --- | --- |
| The intended field ranks poorly | Declaration names, aliases, summaries, matching strategy and query |
| The field ranks well but is absent from the actual prompt | Host projection order and provider context trimming |
| Both relevant fields are in the actual prompt, but the model selects the wrong one | Domain instructions, distinguishing metadata and model interpretation |
| Correct path, invalid member or replacement | Runtime match count, completeness, collection paths, selected member reference, validation and retry ordering |
| Correct retrieved evidence, wrong answer | Synthesis inputs and decoded answer, separately from structural execution; previous evidence, answers and generated purposes should be absent from the synthesis references |
| A non-document request produces a read or invalid ID 0 | Application conversation policy and the selected action; `respond` uses ID 0 with response text in `detail`, not a document field |

`SBJAssistantMessage.evidence` is independent of conversational text. It is displayed in italics below the answer only when view diagnostics are enabled and remains present in explicit exports. This allows evidence inspection without inserting tool output into ordinary conversation.

`printInstructions()` is useful for inspecting policy, but a guided preview is not proof that a declaration reached the model. Export the latest request before submitting another if you need to retain the detailed trace. Do not add domain-specific guesses to the structural resolver to hide a model interpretation problem.

## Method diagnostics

The guided trace reports the number of projected semantic methods, the number with authorized execution modes, the exact provider-facing method signature rows, the selected action and typed argument-array text, and the terminal execution outcome. The same projection and provider token budgets apply to method rows. A failed invocation is not automatically repeated: the host has no general rollback guarantee for external effects. An authorized calculation or preview reports the actual result directly, without a second inference. A proposal is reviewed through the normal transaction. Exported method arguments, results and projected changes may contain sensitive application data.
