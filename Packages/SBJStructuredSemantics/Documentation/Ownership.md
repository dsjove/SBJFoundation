# Ownership and human operations

A named piece of information is owned by another piece of information. Its contextual title and semantic type describe that relationship and the kind of thing owned; its storage type is an implementation concern. For example, Ingredients describes a recipe's possession of ingredients. An actual ingredient may be named Parsley. Names need not be unique.

## Declared meaning and current information

The catalog describes what can exist without constructing an instance. A snapshot supplies current occurrences, member references and values. A description of a kind of ingredient is not a description of the particular Parsley in a recipe. Conversely, a description of a named runtime occurrence does not establish all its current values. The caller selects the source and requested information explicitly. `SBJPathNavigation.Source` distinguishes declaration navigation from snapshot navigation.

## Ownership vocabulary under consideration

| Cardinality | Meaning | Referencing |
| --- | --- | --- |
| One | Exactly one named property | Property name |
| Zero or one | A named property that may be absent | Property name |
| Zero or many | A possession with potentially many members | Names when supported; ordinal when supported |

Name and ordinal are independent capabilities. Names can repeat; an ordinal, where supported, is one-based externally. A keyed possession uses the declared member name when available and otherwise its key. A possession without ordinal support has no implied positional order. A numeric name must remain distinguishable from an ordinal. No separate ordering flag is needed to express positional references.

## Human operations

- Describe: obtain declared meaning and immediate keys.
- Read: obtain the current value or a bounded list of member references, without recursively expanding every member.
- Write: establish or replace one typed value, including an absent optional where supported. Append is an explicit insertion at the last position, not an ambiguous assignment.
- Remove: terminate optional or member ownership, or clear many-valued ownership.
- Insert: establish a member at an ordinal, first or last position when supported.
- Move: change a member's ordinal when supported.

Construction must respect declared default and collection-element creation policies. Insufficient construction information may make insertion unsupported. General initializer reconstruction, semantic selection criteria and disambiguation beyond available references require additional design. Operations require explicit exact addresses; an ambiguous name must never select an arbitrary member.

The executable ownership operations are listed in SemanticTransactions.md. Literal key paths remain supported. Typed ordinal components may appear within exact nested paths. Grouped approximate resolution evidence remains literal-key based. Ownership-specific read projections remain future work. Underlying collection traversal may enumerate all members even when emitted evidence is bounded.

## Transaction boundary

Ownership operations identify typed transformations. For live documents, use the [structural transaction contract](../../SBJStructure/Documentation/StructuralTransactions.md) for isolation, candidate-bound approval, authorization enforcement and verified commit. Semantic member identity and continuity remain distinct from document revision continuity. Local detached operations need no host. Exact-path assignment and ownership staging are available through [Semantic transactions](SemanticTransactions.md).

## Current application scope and deferred operations

The current application requires Write, Remove, Insert and ordinal Move. These are semantic operations, not a prescribed AI tool inventory. Move in this scope changes ordering within one ordered possession and does not establish or terminate ownership. Its destination is a one-based final ordinal after the move, or up, down, first, or last relative to the current authoritative position. A numeric literal name is not an ordinal.

Transfer (cross-possession move) and Copy are recognized future operations, not variants silently accepted by ordinal Move. Transfer would terminate one ownership relationship and establish another atomically, preserving identity where supported. Copy would establish another possession while leaving the source unchanged; identity creation, owned descendants and external references require domain-defined duplication semantics. Neither contract is settled enough to publish an executable API or native tool. They are intentionally deferred.

Search/selection is deferred pending an architecture-wide discussion reaching localization/Localizable; no natural-language matching or typed filtering grammar is chosen here. Declared method invocation already exists at lower layers; its future AI communication contract is deferred until Character gameplay requirements emerge.

## Example: character possessions and references

A character has one name, may have a defense rating, and owns many inventory entries. Prepared spell entries belong to a character while their referenced spell definitions may be shared. The ownership relationship is not interchangeable with a reference to another value. Two potions may share a title, but they do not share an address or necessarily an identity. Establishing an optional rating should not require a separate human-visible creation operation before assignment. A third prepared spell is a position only where order is supported; a spell literally named “3” is not that position. When a consumer performs a move, an ordinal is a final position in the same possession. It must not silently become cross-container transfer or duplication. The latter operations need distinct domain decisions about preserving identity and references, and remain deferred as described above.
