# Semantic matching and retrieval

The normative [Design principles](DesignPrinciples.md) govern this implementation.

## Responsibilities

SBJStructure owns declarations, names, aliases, vocabulary, atomicity, collection metadata and identities. SBJStructuredAI owns semantic retrieval and the translation of canonical declarations into the existing model-facing path contract. Inference and semantic matching are independent strategies. Domain instructions and the existing structural encoding are retained.

`SBJSemanticReadSnapshot.semanticIndex` is an immutable projection built once per snapshot from the catalog-backed static declarations. It retains a representative canonical declaration for each projected entry (except synthetic member metadata), primary name, aliases, source identifier, ancestry, descriptions, kind and the model-facing template. The index contains no instance values or collection member names. The existing model-facing projection merges compatible enum payload declarations and transparently folds optionals; the canonical catalog still exposes the full structure. Dictionary key declarations are not indexed as executable value paths because the current model-facing contract addresses values directly.

## Strategies

`SBJAISemanticMatchingStrategy` supplies scores in entry order. `SBJAILexicalSemanticMatching` uses exact primary-name and alias matches, source-name tokens, ancestor context and descriptive metadata. Scores are normalized ranking weights, not confidence probabilities. Statistical matching is advisory and replaceable; explicit structural browsing does not require a successful match. Set `configuration.reasoning.automaticRetrievalHints` to `false` at construction to omit automatic ranked hints and expression-based runtime member hints in guided and autonomous turns. Explicit `findPaths`, guided `searchStructure`, structural browsing and historical reference revalidation remain available. Automatic hint delivery and model-requested discovery are distinct. The autonomous coordinator no longer applies a fixed score cutoff; returned candidates are bounded by context and count. See [Adherence review](AdherenceReview.md). Ties prefer shorter paths then declaration order.

Lexical retrieval removes common conversational words and first/second-person possessives (`my`, `your`, `our`) from the query, normalizes possessive suffixes and preserves property qualifiers. Each address component retains its primary name, alternative aliases and source identifier. The alternatives are not merged into a bag of words. Declared and realized components use the same representation and scoring function.

For each local nomenclature alternative, align exact tokens first and then bounded approximate token matches. Each query token contributes at most once. Unmentioned ancestors are optional: greedily add the best scoring alternative of a remaining ancestor only when it improves the score. The algorithm is deterministic, not an exhaustive alignment search. Let `M` be the matched token mass (exact tokens contribute one; eligible typo matches contribute normalized edit similarity), `Q` the number of distinct query tokens, `N` the total number of tokens in the selected nomenclature phrases and `U` the fraction of address positions still unresolved. The address score is `2M / (Q + N + U)`. The best local alternative wins. An exact complete address can score one; an unmatched local qualifier always contributes to the denominator, including in a named-member query. Unresolved slots contribute a fractional completeness cost derived from the address itself, rather than a fixed penalty. Descriptions are a separate fallback: exact query coverage divided by the size of the union of local nomenclature and description vocabulary. Take the larger of the address and description similarities. This diffuse-evidence normalization is a design choice, not a calibrated probability. Approximate matching uses a bounded edit budget (one edit per four characters of the shorter word, at most two, maximum word length 64); shorter identifiers require exact matches. These constraints bound typo eligibility, not the final relevance score. No fixed ranking floors or ceilings are imposed; full floating-point precision is retained when ordering candidates.

`SBJAIHybridSemanticMatching` combines lexical similarity `L` and a valid embedding similarity `E` as `L + (1 - L) * E`. This continuous complementary-evidence function preserves a perfect lexical match and admits embedding-only candidates, including weak ones. It is a ranking function, not a probability or calibrated evidence model. Missing, invalid or failed embeddings leave lexical scores unchanged; cancellation is propagated. Candidate count and provider budgets remain independent of relevance.

The standard strategy on supported Apple silicon platforms uses `NLEmbedding.sentenceEmbedding(for: .english)`. One actor owns the embedding model and serializes its use. It caches up to 4096 normalized declaration vectors by normalized retrieval text (including realized address names), not document identifiers or user queries. Once the cache reaches capacity, further uncached vectors are computed on demand. Model preparation occurs during session prewarming; declaration vectors are populated lazily on the first search. If the system embedding is unavailable, matching remains lexical. There are no new Swift package dependencies or explicit asset downloads. Other platforms compile the lexical implementation; external providers may be used on Intel builds.

Select a strategy independently of the model using `configuration.reasoning.semanticMatching` (default: `SBJAIHybridSemanticMatching.standard`), for example:

```swift
let assistant = try await SBJAIAvailability.makeAssistant(
    document: documentAccess,
    configuration: .init(
        domainInstructions: domainInstructions,
        reasoning: .init(semanticMatching: SBJAILexicalSemanticMatching())
    )
)
```

For a different embedding model, implement `SBJAIEmbeddingProvider` and pass `SBJAIHybridSemanticMatching(embedding: provider, name: "provider+lexical")`. For a fully different ranking approach, implement `SBJAISemanticMatchingStrategy` directly. The factory accepts the same strategy selection. The shared configuration supplies the default matching strategy.

## Model-facing contract

Both Apple and external backends register the shared read-only tool `findPaths(query:)`. The query can describe a field concept or a named address. The configured matching strategy determines language coverage. Results are compact JSON independent of the selected structural schema encoding:

```json
{"strategy":"lexical","candidates":[{"path":["People","*","Jacket","Size"],"memberPositions":[2],"kind":"value","score":0.82,"lexical":0.82,"writable":true}]}
```

The example uses illustrative metadata and scores. An embedding score is included when available; optional depth is included when nonzero. Writability is a structural hint, not permission to perform a mutation. The path is a declaration template; optional `address` contains the realized keys. Use that address when supplied and resolve remaining wildcard slots. `memberPositions` are one-based placeholder positions, including set selectors and every nested collection layer. For live reads or edits, replace each placeholder with an actual key from `readKeys`, resolving outside-in. For an ordinary metadata query, use the existing `readDescription` conventions (omit set member selectors; array/dictionary metadata may use `*`). Do not treat a semantic score as authorization, a unique member identity, or a current value. Existing mutation approval and validation remain unchanged.

The search executor rejects empty or oversized queries, checks cancellation and snapshot validity, returns at most five candidates, and drops lower-ranked results to fit the per-tool token budget. A hard 4096-byte output ceiling also applies when provider metrics are unavailable. Diagnostics include index size, strategy, preparation duration, the actual tool call, candidate paths, scores and timing.

## Unified semantic addresses in guided reasoning

Static declarations define possible addresses; the current snapshot supplies realized member keys. Both are semantic path components with equal authority. `SBJAIRuntimeMemberIndex(snapshot:)` obtains addressable keys and semantic titles through the deterministic `.keys` resolver, processing outer collections before nested ones. The reusable declaration index and the request-local member index are physically separate to respect their different lifetimes.

Guided retrieval combines static entries and concrete addresses in one matching-strategy call. Matching member names realize wildcard components, and semantic titles become aliases. The realized name or alias occupies the corresponding ancestor position in the entry, including in the embedding text. A member key at the leaf becomes the local primary name. The same lexical or hybrid strategy scores all entries; no additional weight or penalty is assigned to a fully addressed key based on its origin. Ranked results preserve each concrete address alongside its declaration template. Properties and nomenclature-defined methods share this mechanism. Historical addresses are supplied independently of query wording.

For example, `Pantry By ID / stock-002 / Quantity` competes directly with other semantic addresses. Each realized address receives an independent numbered row; unresolved templates remain available for discovery. Template paths and member positions remain the execution and metadata contract for custom interpreters. A duplicate member title such as `Olive oil` does not collapse two different concrete addresses into one identity.

Discovery is not resolution. Concrete addresses are rebuilt from the current snapshot every request, never cached as static declarations. Before read, edit or method invocation the resolver checks the selected keys against the current parent; the coordinator also checks document identity and revision. An explicit reference to a previously resolved owner whose key was removed or renamed requires clarification rather than silently substituting a different member or the owning document. A key is an address, not a globally stable identity; deleting an object and creating a different object at the same key cannot be distinguished without domain-supplied stable identity. Ordinals are positional and cannot be inherited as stable historical identities.

Historical keys are revalidated for every retained reference, regardless of the current expression. Current addresses join fresh retrieval candidates; unavailable or positional references are marked as such. The model determines whether any reference is intended. Selecting an exact key cannot silently resolve to a different display title. A key does not establish continuity of object identity across revisions.

Generic phrase similarity supports bounded approximate matching of declared names and runtime key/title phrases. Short and numeric keys can match exactly. Ordinal syntax is an addressing convention, not a linguistic rule. Candidate realization is bounded; it is not an exhaustive Cartesian product or a parser of commands. No phrase recognizer constrains the selected operation or receiver. The scan permits up to 4,096 collection queries and 8,192 identities, with up to 4,096 realized addresses and bounded matching and prompt projections. The interpreter can request further discovery. Autonomous `findPaths` also ranks realized addresses with declared templates; `findMembers` and `readKeys` remain available.

## Choosing a matching strategy

Start with lexical matching when your declarations have descriptive names, aliases and domain metadata, or when measuring a model's own semantic understanding. Hybrid matching is useful when vocabulary differs and the embedding model captures the relationship. It adds preparation and search work and can reorder otherwise useful candidates. Neither strategy selects the final field or proves the user's intent. A model can choose an appropriate visible declaration even if retrieval did not rank it; it can also select the wrong declaration despite a good ranking.

Prefer good metadata to application-specific synonym rules in the resolver. If two fields genuinely mean different things (for example, basic hit points and maximum hit points), describe the distinction in SBJStructure metadata or application domain instructions. Use the diagnostics to see what was ranked, what was actually presented, and what was selected.

English sentence embeddings are not a multilingual translation system. The static declaration index does not contain live member names or values. Guided reasoning projects the current member keys into the same semantic address ranking; autonomous sessions also use live collection discovery. See [Context and diagnostics](AdaptiveContext.md) for automatic hints and context budgeting, and [Evaluation](Evaluation.md) to compare matching strategies with the same model and questions.

## Semantic methods

Guided reasoning uses `snapshot.guidedSemanticIndex`, which adds nomenclature-defined methods to the ordinary property index. A method's name, aliases, descriptive text and child parameter nomenclature are searchable. Method entries have `kind == "method"`; their final path component is a signature-qualified method identifier, not a property name. Collection receiver paths use the existing wildcard slots and matched runtime names. A method is a candidate for interpretation, not an automatic call. `snapshot.semanticIndex` and the native property tools remain unchanged. See [Semantic methods](SemanticMethods.md) for authorization and execution.
