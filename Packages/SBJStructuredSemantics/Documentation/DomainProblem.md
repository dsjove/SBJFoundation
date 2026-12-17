# SBJStructuredSemantics — domain problems

## The model should not need a private integration guide for every team

The UI engineer can bind a control directly to a known inventory member. Later, the search, support automation and AI teams need to discover targets that are not already selected by a screen. Without a shared contract, each team learns how character data is nested, writes its own traversal and decides what to do when multiple names match. A refactor of inventory storage can now become a coordinated release across several independent clients.

SBJStructuredSemantics describes declared relationships, current occurrences, exact paths and typed operations using the existing structural metadata. One value, optional values and many owned values are domain relationships, not Swift storage types. A shared spell definition is different from the prepared entry a character owns. A team can discover what a character may contain even before QA has created a campaign; instance discovery answers a different question. This reduces bespoke storage-specific lookup logic, without requiring every client to use a language model.

## Establish a common meaning for an ambiguous result

QA supplies two Healing Potion entries in different containers. One client's lookup takes the first match while another insists on the full path. Both may consider their implementation reasonable, yet neither behavior is a shared product decision. Semantic resolution can consider partial keys in different orders, omit intermediate owners and retain contextual candidates. It does not invent combinations across owners. Duplicate names, bounded incomplete results, numeric names and one-based ordinals where order is supported must remain distinguishable.

Exact navigation is not approximate resolution. A score describes correspondence, not confidence in a person's intent. Lexical matching is not spelling correction, synonym invention or natural-language interpretation; the consumer handles those questions. The current weighting does not implicitly penalize depth; ownership-first or sibling-first preferences require explicit future work. A common vocabulary projection can consolidate equal selected terminology without erasing distinct meanings or distinct ownership locations when those are needed. Which projection a consumer selects and how it communicates results stay outside the semantic package.

## Reuse operations as well as lookup

When the automation team needs to rearrange prepared spells, an old ordinal cannot stand for stable identity after a reorder. Exact-path assignment and supported insertion, removal and ordinal move staging share existing model construction and structural transaction contracts. Ordered compound transformations allow several steps against one isolated candidate, reviewed and committed together; each step resolves against the preceding result, not automatically the original member identity. Revision-bound selection, authorization and verified persistence remain separate responsibilities. Cross-possession transfer, copying, generalized ownership projections and richer search policies remain design work.

In the delivered product, a duplicate name should not select a different member merely because the request came from a support tool rather than the application’s other dynamic interface. A common targeting contract makes ambiguity and incomplete information visible consistently, while leaving interaction design to each consumer. For a fixed inventory of commands, explicit typed functions are simpler. When a second or third dynamic access path appears, compare the work required to support duplicate labels, an empty campaign, a missing value, a reordered collection and a storage change. Verify that ambiguity is reported consistently rather than guessed away. The investment removes dependencies between independently developed clients and the incidental representation of our model.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
