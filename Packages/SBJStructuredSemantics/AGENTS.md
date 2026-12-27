# SBJStructuredSemantics

## Required reading

Read the [repository instructions](../../AGENTS.md) first, including their task-specific required reading. Use the [package README](README.md) as the shared documentation index. Read the owning architecture, interface, feature and verification guides relevant to the task before changing their contracts, implementation or tests. Open linked files directly from the checkout.

## Package-specific guidance

Use SBJStructure for revision-bound transaction coordination when live document operations require it. Do not duplicate its candidate staging, approval enforcement or commit verification. Keep semantic target and member continuity independent of document revision continuity.

Reuse the corresponding Structure coordinator for exact semantic assignments: detached staging or single-property prospective precheck. Consume declared property overlay metadata through the catalog; do not duplicate validation or introduce a second transaction engine. Require the document revision at which an address was selected; resolve literal keys on detached state and preserve structural outcomes and errors. Do not reuse cached mutation locations or silently reselect a target after a revision change.

Own operational and projection semantics, not the language or interaction used to convey them. Consolidate terminology through the shared projection contract; preserve distinct selected meanings, literal identities, ownership when required and completeness. Keep consumer-specific adapters, communication representations, selection policies and resource accounting outside this package.

SBJStructure owns traversal algorithms and traversal order. Use its walker for declaration catalog construction and bounded resolution, with semantic navigation or declaration metadata as the immediate-child source; do not maintain an independent recursive or queued ownership-first/sibling-first scheduler. Semantic key correspondence, ranking, grouped ownership and match-tier projection remain in this package. See [Semantic paths](Documentation/SemanticPaths.md) and [Structure traversal ownership](../SBJStructure/Documentation/Architecture.md#traversal-ownership).
