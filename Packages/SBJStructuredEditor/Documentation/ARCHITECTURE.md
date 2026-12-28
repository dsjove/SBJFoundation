# Architecture

Public SwiftUI entry points accept a mutable structural value and a session presentation model. Traversal/projectors convert shared metadata to editor rows; dispatch selects controls using type, configuration and registry overrides. Bindings and collection actions change model values through the available structural operations. Layout, accessibility, focus, search, expansion and issue navigation are presentation responsibilities. Shared nomenclature and domain validation remain in lower packages; report/help integration delegates to their respective packages.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md), [SBJHelp](../../SBJHelp/README.md), [SBJStructuredReport](../../SBJStructuredReport/README.md)

See [Public interfaces](PublicInterfaces.md) for usage.

## Reusable lower-layer services

Binding erasure and parsed text draft state come from SBJUIVocabulary. Numeric editing formatters, runtime case discovery and collision-safe collection replacement come from SBJLocalization. Measurement-system unit filtering and structural mutation semantics come from SBJStructure. The editor owns control choice, draft lifetime and commit policy, not the generic primitives. The shared inline text draft consumes each parsed proposal once, at submission, before passing it to the existing typed assignment binding.

Editor labels consume SBJStructure's resolved primary names, including ordinary properties, enum cases and associated payloads. Explicit presentation overrides are still presentation-only. Source identity and ordinal/typed paths remain independent of these labels.

## Structural transactions

There is one editor: canonical metadata supplies immediate structural nodes; access determines whether an occurrence has an editing operation; the shared row projection determines visible values and navigation; `SBJEditField` renders a typed binding using the standard value-control factory. Neither control selection nor row inclusion branches on the transaction mode.

Direct typed assignment remains the default. A host can supply an isolated candidate and review its full invariants before committing; the editor retains its comparison baseline. Prospective automatic assignment is for a live reference graph without a detached baseline. Its typed setter delegates to the [SBJStructure prospective transaction](../../SBJStructure/Documentation/StructuralTransactions.md) for property constraints, owner precheck, revision and authorization. Full candidate invariant diagnostics are not run automatically by the live composition. No rollback or device feedback confirmation is implied.

The common assignment factory constructs only available operations; construction never performs a precheck, transform or write. The registry prepares a proposed value before either strategy receives it. It cannot replace the model binding or choose another target. Exact-type editors and property line items receive the binding that routes through the chosen assignment. Collection creation and membership operations are shown when supported by access and structural presentation annotations. Prospective mode does not offer topology replacement.

The host must account for replacement/removal of a live owner and other relevant state in its revision. A prospective control's identity includes the captured reference owner and revision; a stale proposal is rejected, not retried. Validation failure is reported at the shared field boundary. Direct editing retains its existing model-validation and comparison behavior.

Property overlays use the same field and assignment contracts. Their logical title and identity belong to the outer structural occurrence, their feedback comes from the declared read operand, and their typed control comes from the declared write operand. See [Traversal and rendering](TraversalAndRendering.md).
