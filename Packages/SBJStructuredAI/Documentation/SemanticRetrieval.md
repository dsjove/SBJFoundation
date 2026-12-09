# Semantic matching and retrieval

## Responsibilities

SBJStructure owns declarations, names, aliases, vocabulary, atomicity, collection metadata and identities. SBJStructuredAI owns semantic retrieval and the translation of canonical declarations into the existing model-facing path contract. Inference and semantic matching are independent strategies. Domain instructions and the existing structural encoding are retained.

`SBJSemanticReadSnapshot.semanticIndex` is an immutable projection built once per snapshot from the catalog-backed static declarations. It retains a representative canonical declaration for each projected entry (except synthetic member metadata), primary name, aliases, source identifier, ancestry, descriptions, kind and the model-facing template. The index contains no instance values or collection member names. The existing model-facing projection merges compatible enum payload declarations and transparently folds optionals; the canonical catalog still exposes the full structure. Dictionary key declarations are not indexed as executable value paths because the current model-facing contract addresses values directly.

## Strategies

`SBJAISemanticMatchingStrategy` supplies scores in entry order. `SBJAILexicalSemanticMatching` uses exact primary-name and alias matches, source-name tokens, ancestor context and descriptive metadata. Scores are normalized ranking weights, not confidence probabilities. Ties prefer shorter paths then declaration order.

Lexical retrieval removes common conversational words and first/second-person possessives (`my`, `your`, `our`) from the query, without removing qualifiers such as `maximum`, `optional` or collection names. Exact normalized name or alias matches receive the strongest lexical weights: a directly addressable declaration scores 1.0, and one requiring live member selection scores 0.94. A query matching only part of a qualified name or alias is capped at 0.90. Other partial member matches receive a small penalty when the query supplies no distinguishing ancestor terms. For example, `What is my qty?` should favor a field with alias `qty` over one with alias `max qty`; `max qty` favors the qualified field instead. A request mentioning a collection can still rank a member property first. These are general ranking heuristics, not an intent classifier. The original expression is always available to the model.

`SBJAIHybridSemanticMatching` combines lexical scores with a swappable `SBJAIEmbeddingProvider`. A direct exact lexical match retains its maximum score; other matches can gain a bounded cosine-similarity boost, potentially changing their order. The weight (0.65) and similarity threshold (0.50) are heuristics, not trained or calibrated values. The lexical score is retained when embeddings are unavailable or fail. Cancellation is propagated rather than treated as an embedding failure.

The standard strategy on supported Apple silicon platforms uses `NLEmbedding.sentenceEmbedding(for: .english)`. One actor owns the embedding model and serializes its use. It caches up to 4096 normalized declaration vectors by schema text, not document identifiers or user queries. Once the cache reaches capacity, further uncached vectors are computed on demand. Model preparation occurs during session prewarming; declaration vectors are populated lazily on the first search. If the system embedding is unavailable, matching remains lexical. There are no new Swift package dependencies or explicit asset downloads. Other platforms compile the lexical implementation; the assistant is disabled on Intel builds.

Select a strategy independently of the model using `configuration.reasoning.semanticMatching` (default: `SBJAIHybridSemanticMatching.standard`), for example:

```swift
let assistant = SBJAIAvailability.makeAssistant(
    snapshot: snapshot,
    configuration: .init(
        domainInstructions: domainInstructions,
        reasoning: .init(semanticMatching: SBJAILexicalSemanticMatching())
    )
)
```

For a different embedding model, implement `SBJAIEmbeddingProvider` and pass `SBJAIHybridSemanticMatching(embedding: provider, name: "provider+lexical")`. For a fully different ranking approach, implement `SBJAISemanticMatchingStrategy` directly. All factories accept the same strategy selection. The shared configuration supplies the default matching strategy.

## Model-facing contract

Both Apple and external backends register the shared read-only tool `findPaths(query:)`. The query should be an English field concept, not a full command or live member selector. Results are compact JSON independent of the selected structural schema encoding:

```json
{"strategy":"lexical","candidates":[{"path":["People","*","Jacket","Size"],"memberPositions":[2],"kind":"value","score":0.82,"lexical":0.82,"writable":true}]}
```

The example uses illustrative metadata and scores. An embedding score is included when available; optional depth is included when nonzero. Writability is a structural hint, not permission to perform a mutation. The path is a declaration template. `memberPositions` are one-based placeholder positions, including set selectors and every nested collection layer. For live reads or edits, replace each placeholder with an actual key from `readKeys`, resolving outside-in. For an ordinary metadata query, use the existing `readDescription` conventions (omit set member selectors; array/dictionary metadata may use `*`). Do not treat a semantic score as authorization, a unique member identity, or a current value. Existing mutation approval and validation remain unchanged.

The search executor rejects empty or oversized queries, checks cancellation and snapshot validity, returns at most five candidates, and drops lower-ranked results to fit the per-tool token budget. A hard 4096-byte output ceiling also applies when provider metrics are unavailable. Diagnostics include index size, strategy, preparation duration, the actual tool call, candidate paths, scores and timing.

## Runtime member identities in guided reasoning

Static declaration retrieval and runtime member discovery serve different purposes. The first finds field templates; the second recognizes the identities of actual members of collections in the current snapshot. `SBJAIRuntimeMemberIndex(snapshot:)` obtains addressable keys and semantic titles through the existing deterministic `.keys` resolver. It processes outer collections before nested ones and preserves both the declaration template and concrete parent collection path. This is a request-local index, rebuilt from the current immutable snapshot rather than retained across document revisions.

For example, the recipe sample may contain `stock-002` with the title `Olive oil` under `Pantry By ID`. A question about the quantity of `stock-002` gives the model a matching member identity and prioritizes the declaration `Pantry By ID / * / Quantity`. A follow-up naming `stock-001` can prioritize the same field template. The original question, other declaration candidates and history remain available. The two entries named `Olive oil` are not merged; if the request does not specify a unique key, resolution can ask for clarification. A successful match is not proof of user intent or authority to edit.

The index matches contiguous normalized words rather than arbitrary substrings. It recognizes explicit ordinal keys; ordinary numeric scalar values and generic unnamed ordinal labels do not trigger automatic name hints. This favors precision over exhaustive entity recognition: indirect references, arbitrary paraphrases, numeric keys and names that coincide with ordinary language may still need model interpretation or explicit discovery. The selected semantic matching strategy continues to rank static declarations; member-specific suggestions use lexical scores on the remaining question terms, and are supplemental, not replacement scores. If no field concept or useful historical field is identified, member matches can be supplied without promoting unrelated fields.

The scan is bounded to 4,096 collection queries and 8,192 identities. The request retains at most 24 matched identities; the Apple prompt includes only those relevant to visible declarations within a 1,600-byte member section. No exhaustive list of all names is sent to the model. A partially enumerated parent, a truncated match set, or uncertain member extraction does not permit automatic binding. The resolver still verifies all selected members against the current snapshot. An unrelated unaddressable collection does not disable automatic binding for a fully enumerated parent. Diagnostics expose match counts, completeness, matched paths and scoped declaration preferences. The autonomous strategy continues to use `findMembers` and `readKeys` discovery tools.

## Choosing a matching strategy

Start with lexical matching when your declarations have descriptive names, aliases and domain metadata, or when measuring a model's own semantic understanding. Hybrid matching is useful when vocabulary differs and the embedding model captures the relationship. It adds preparation and search work and can reorder otherwise useful candidates. Neither strategy selects the final field or proves the user's intent. A model can choose an appropriate visible declaration even if retrieval did not rank it; it can also select the wrong declaration despite a good ranking.

Prefer good metadata to application-specific synonym rules in the resolver. If two fields genuinely mean different things (for example, basic hit points and maximum hit points), describe the distinction in SBJStructure metadata or application domain instructions. Use the diagnostics to see what was ranked, what was actually presented, and what was selected.

English sentence embeddings are not a multilingual translation system. The static declaration index does not contain live member names or values. Guided reasoning supplements it with the request-local runtime member index; autonomous sessions use live collection discovery. See [Context and diagnostics](AdaptiveContext.md) for automatic hints and context budgeting, and [Evaluation](Evaluation.md) to compare matching strategies with the same model and questions.
