# Resolved-path communication

The LLM derives approximate keys from the prompt, earlier conversation and vocabulary. It may use its linguistic understanding to translate an alias or synonym into an actual key. The semantic resolver operates on the explicit key list, not prose. It supports partial or reordered paths under SBJStructuredSemantics' matching rules.

Resolution returns ranked candidate evidence from Semantics. A full match covers every supplied key occurrence after optional root orientation, allowing reordered keys and intermediate ownership components. When any full matches are observed, Semantics returns only those full matches, subject to its bounds; otherwise it returns partial matches. AI consumes this tier without filtering or reranking. A candidate may contain dependent branches: for example, if owners A and B have different named possessions, the possessions under A must not be combined with the possessions under B. Preserve the grouping when selecting a concrete path. Weight is structural correspondence, not confidence in user intent. A fully matched candidate is not automatically the intended one.

Unmatched keys identify supplied occurrences left over for a candidate; unrecognized keys identify keys not found in the explored structure. Incomplete exploration cannot establish absence. Candidate addressability, observed key coverage and completeness are independent; none confers authority. When evidence is insufficient, the model may refine the keys, resolve a single key to discover possible locations, describe an exact candidate, or ask the user a focused question.

An exact path is ordered and relative to the root. It uses literal keys and one-based ordinals; a numeric-looking name is a key, not an ordinal. An empty path denotes the root. Approximate root normalization is not permission to invent or rewrite exact addresses. Exact navigation validates the current source.

Description returns nomenclature and immediate child structure. Read returns typed current values only when exposed. When command authority is connected, describe also returns permitted declared methods with literal signatures and ordered parameter declarations. Invoke requires an exact current receiver, a disclosed signature and explicit ordered operands; its result distinguishes review, dispatch and acknowledgment. Writes and collection edits require the corresponding capability and exact resolved path; they remain subject to the host transaction contract. Missing or ambiguous members and unsupported operands are not guessed.

Typed read evidence and the bounded internal value grammar retain explicit value kinds, including composites. Native mutation arguments need only the exact path and a value. The value is a native scalar (Boolean, number, string literal or explicit null), not a tagged declaration of a Swift type. The actual declaration selected by the path determines construction through Semantics and Structure. Use exact literal strings for precision-sensitive numbers or a declared payload-free case name; a literal string is not an expression or serialized object. For example:

```json
{"path":[{"key":"Oven Temperature"}],"value":220}
```

The same scalar boundary applies to assignments within a transform and disclosed command arguments. Explicit null differs from a literal string containing “null” and from a missing argument. Arbitrary compound construction remains unavailable to native generation; typed read evidence is not an argument schema. No executable Swift or generated object serialization. Consult the native argument guides or actual audit for the precise available schema. See [Instruction contract](InstructionContract.md), [Document transactions](DocumentTransactions.md) and the SBJStructuredSemantics path contract for the underlying matching and traversal rules.


## Representation

The actor exchanges typed semantic requests and evidence. Provider schemas and encoders adapt evidence without changing its meaning or authority. Preserve scalar distinctions, literal keys, ordering and dependent branches. Native structured results do not use YAML anchors. Encoding and traversal have independent limits; an incomplete projection does not establish absence.

Resolution has one observed-coverage status and one overall completeness flag:

| `status` | Meaning when `complete: true` | Meaning when `complete: false` |
| --- | --- | --- |
| `fullMatch` | Returned full-match tier is exhaustive. | Full matches observed; further matches or member alternatives may be missing. |
| `partialMatch` | No full match; returned partial tier is exhaustive. | Partial matches observed; further exploration could find full or partial matches. |
| `noMatch` | No matching candidate in the explored source. | No candidate disclosed; evidence cannot prove absence. |

The overall `complete` is the semantic aggregate of search and candidate expansion completeness, not a claim of addressability or uniqueness. Those underlying completeness facts remain available in the typed result and are not independently encoded as top-level flags. The omitted partial tier is deliberate, not truncation. `status` never counts addresses or chooses one matching candidate. Two full matches are returned as two candidates (or a grouped path when applicable); a nonaddressable full match is still a full match.

Every candidate retains its `path`, `addressKind` (exactAddress, groupedAddresses or notAddressable) and candidate-local `complete` (whether its disclosed expansion is complete). Nonempty `unmatchedKeys` identify missing supplied occurrences; the field is omitted for full matches. Concrete address declaration facts remain as before. The response retains `unrecognizedKeys` including when empty, and noMatch is provisional when complete is false. Numeric weight and redundant match/ambiguity flags are not communicated. A grouped path is not an operand; choose a concrete supported path and revalidate it. Never infer intended targets or permission from candidate count or ordering.

Paths use the same native key/ordinal component objects as arguments. YAML is reserved for static instructional data. Native argument decoding errors return invalidArguments evidence before actor dispatch; cancellation and execution failures are not converted into argument failures. Answer when evidence is sufficient; do not impose a mandatory tool sequence.

Description evidence exposes immediate `members` with semantic `name` and full typed `path` when enumeration is complete and the name is unique. Duplicate or incompletely enumerated names carry `addressKind: notAddressable`; no occurrence or ordinal is invented. This matches the runtime actor's existing disclosed-path admission rule.
