# Resolved-path communication

The LLM derives approximate keys from the prompt, earlier conversation and vocabulary. It may use its linguistic understanding to translate an alias or synonym into an actual key. The semantic resolver operates on the explicit key list, not prose. It supports partial or reordered paths under SBJStructuredSemantics' matching rules.

Resolution returns ranked candidate evidence. A candidate may contain dependent branches: for example, if owners A and B have different named possessions, the possessions under A must not be combined with the possessions under B. Preserve the grouping when selecting a concrete path. Weight is structural correspondence, not confidence in user intent. A fully matched candidate is not automatically the intended one.

Unmatched keys identify supplied occurrences left over for a candidate; unrecognized keys identify keys not found in the explored structure. Incomplete exploration cannot establish absence. AddressKind reports exactAddress, groupedAddresses or notAddressable; matchKind reports allKeysMatched or partialMatch; complete indicates enumeration completeness; neither confers authority. When evidence is insufficient, the model may refine the keys, resolve a single key to discover possible locations, describe an exact candidate, or ask the user a focused question.

An exact path is ordered and relative to the root. It uses literal keys and one-based ordinals; a numeric-looking name is a key, not an ordinal. An empty path denotes the root. Approximate root normalization is not permission to invent or rewrite exact addresses. Exact navigation validates the current source.

Description returns nomenclature and immediate child structure. Read returns typed current values only when exposed. When command authority is connected, describe also returns permitted declared methods with literal signatures and ordered parameter declarations. Invoke requires an exact current receiver, a disclosed signature and explicit ordered operands; its result distinguishes review, dispatch and acknowledgment. Writes and collection edits require the corresponding capability and exact resolved path; they remain subject to the host transaction contract. Missing or ambiguous members and unsupported operands are not guessed.

Typed values carry their explicit kind and value. The bounded typed internal value grammar supports composites. Its complete recursive shape must not be duplicated in native mutation registration; the destination declaration supplies type authority. Native mutation exposure uses a nonrecursive typed scalar carrier, including tagged null and payload-free enum cases. Arbitrary compound construction remains unavailable to native generation. No executable Swift, untyped expressions or serialized operand strings. Consult the native argument guides or actual audit for the precise available schema. See [Instruction contract](InstructionContract.md), [Document transactions](DocumentTransactions.md) and the SBJStructuredSemantics path contract for the underlying matching and traversal rules.


## Representation

The actor exchanges typed semantic requests and evidence. Provider schemas and encoders adapt evidence without changing its meaning or authority. Preserve scalar distinctions, literal keys, ordering and dependent branches. Native structured results do not use YAML anchors. Encoding and traversal have independent limits; an incomplete projection does not establish absence.

Resolution evidence explicitly reports completeness and unmatched/unrecognized key lists. Paths use the same native key/ordinal component objects as arguments. YAML is reserved for static instructional data.

Resolution status distinguishes candidatesFound, noMatch and incompleteSearch. Native argument decoding errors return invalidArguments evidence before actor dispatch; cancellation and execution failures are not converted into argument failures. Answer when evidence is sufficient; do not impose a mandatory tool sequence.

Description evidence exposes immediate `members` with semantic `name` and full typed `path` when enumeration is complete and the name is unique. Duplicate or incompletely enumerated names carry `addressKind: notAddressable`; no occurrence or ordinal is invented. This matches the runtime actor's existing disclosed-path admission rule. Resolution evidence adds `multipleAddressChoices` for multiple resolved candidates or grouped alternatives; it does not infer user intent or prove uniqueness from incomplete exploration.
