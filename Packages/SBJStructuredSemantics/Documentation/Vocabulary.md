# Static vocabulary and projection semantics

`SBJStructuralSemanticCatalog.dataDefinition(options:)` projects static declared primary names, optional aliases, summary, details and structural hierarchy using `SBJDataDefinitionOptions`. Enum case labels are opt-in (false by default); their declared payload fields remain discoverable. No runtime identities are disclosed. SemanticType is available in the catalog; it is not automatically included in this vocabulary projection.

## Two views of the same selected information

`SBJProjectedDataDefinition.entries` retains the projected hierarchy, including repeated contextual names and virtual collection slots. `terminology` returns a flat, sorted array of distinct literal primary names as `Term` values, each with common aliases and zero or more selected `Meaning` definitions. Virtual slots are excluded, but their descendants are visited. `termCount` counts distinct titles, including slots only when the structural option is selected; for a nonstructural projection it equals the terminology count. Both views retain the source projection's `isCatalogTruncated` indication. Neither view establishes exact runtime addresses.

For example, Chair Material and Cushion Material remain separate in the hierarchy. In the flat terminology view they share the term Material; aliases consolidate, while conflicting selected summaries or descriptions remain separate definitions. When only titles and aliases have been selected, this consolidation says nothing about whether the underlying business meanings are equivalent.

## Consolidation contract

- Match titles and selected definition fields literally, without linguistic inference or case normalization.
- Consolidate identical selected summaries and descriptions, with a sorted union of aliases.
- Combine compatible incomplete definitions only when their compatibility neighborhoods agree; a partially specified definition must not bridge conflicting definitions.
- With no selected definition, aliases belong to the term. With one consolidated definition, include those aliases in that definition. With multiple definitions, keep common aliases separate rather than assigning them to an arbitrary meaning.
- Preserve declaration traversal order for distinct meanings, sort primary names and aliases, and leave the original hierarchy unchanged.

These are semantic projection rules. Choosing a view for a particular consumer and adapting or encoding its results for communication are consumer responsibilities. No communication representation or consumer-specific resource measurements are part of this contract.
