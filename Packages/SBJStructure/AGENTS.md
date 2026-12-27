# SBJStructure agent instructions

## Required reading

Read the [repository instructions](../../AGENTS.md) first, including their task-specific required reading. Use the [package README](README.md) as the shared documentation index. Read the owning architecture, interface, feature and verification guides relevant to the task before changing their contracts, implementation or tests. Open linked files directly from the checkout.


## Traversal ownership

Use the shared `SBJStructuralTraversal` entry points for reusable structural and projected-graph traversal. Keep configurable traversal order, bounded node scheduling and structural access in this package; higher layers supply an immediate-child source and their own semantic matching or presentation policy. Do not create or retain independent ownership-first or sibling-first traversal implementations in consumers. See the [traversal ownership contract](Documentation/Architecture.md#traversal-ownership). Preserve specialized structural identity, active-path cycle and value-access guarantees; do not replace lazy traversal with eager descendant materialization.
