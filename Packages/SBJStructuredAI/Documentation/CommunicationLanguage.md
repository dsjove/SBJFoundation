# Resolved-path communication

The LLM derives approximate keys from the prompt, earlier conversation and vocabulary. It may use its linguistic understanding to translate an alias or synonym into an actual key. The semantic resolver operates on the explicit key list, not prose. It supports partial or reordered paths under SBJStructuredSemantics' matching rules.

Resolution returns ranked candidate evidence. A candidate may contain dependent branches: for example, if owners A and B have different named possessions, the possessions under A must not be combined with the possessions under B. Preserve the grouping when selecting a concrete path. Weight is structural correspondence, not confidence in user intent. A fully matched candidate is not automatically the intended one.

Unmatched keys identify supplied occurrences left over for a candidate; unrecognized keys identify keys not found in the explored structure. Incomplete exploration cannot establish absence. Resolved indicates addressability and complete indicates enumeration completeness; neither confers authority. When evidence is insufficient, the model may refine the keys, resolve a single key to discover possible locations, describe an exact candidate, or ask the user a focused question.

An exact path is ordered and relative to the root. It uses literal keys and one-based ordinals; a numeric-looking name is a key, not an ordinal. An empty path denotes the root. Approximate root normalization is not permission to invent or rewrite exact addresses. Exact navigation validates the current source.

Description returns nomenclature and immediate child structure. Read returns typed current values only when exposed. Writes and collection edits require the corresponding capability and exact resolved path; they remain subject to the host transaction contract. Missing or ambiguous members and unsupported operands are not guessed.

Typed values carry their explicit kind and value. Composite values use the bounded typed wire grammar in the source, not executable Swift or untyped expressions. Consult the native argument guides or actual audit for the precise available schema. See [Instruction contract](InstructionContract.md), [Document transactions](DocumentTransactions.md) and the SBJStructuredSemantics path contract for the underlying matching and traversal rules.


## Representation

The actor exchanges typed semantic requests and evidence. Provider schemas and encoders adapt evidence without changing its meaning or authority. Preserve scalar distinctions, literal keys, ordering and dependent branches. YAML anchors may represent repeated encoded content, but do not create structural identities. Encoding and traversal have independent limits; an incomplete projection does not establish absence.

Compact resolution evidence omits empty unmatched and unrecognized key lists and omits candidate completeness when true; other missing information is undisclosed. The encoding strategy supplies this interpretation guidance.
