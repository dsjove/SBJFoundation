# Architecture

Public SwiftUI entry points accept a mutable structural value and a session presentation model. Traversal/projectors convert shared metadata to editor rows; dispatch selects controls using type, configuration and registry overrides. Bindings and collection actions change model values through the available structural operations. Layout, accessibility, focus, search, expansion and issue navigation are presentation responsibilities. Shared nomenclature and domain validation remain in lower packages; report/help integration delegates to their respective packages.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md), [SBJHelp](../../SBJHelp/README.md), [SBJStructuredReport](../../SBJStructuredReport/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.

## Reusable lower-layer services

Binding erasure and parsed text draft state come from SBJUIVocabulary. Numeric editing formatters, runtime case discovery and collision-safe collection replacement come from SBJLocalization. Measurement-system unit filtering and structural mutation semantics come from SBJStructure. The editor owns control choice, draft lifetime and commit policy, not the generic primitives.

Editor labels consume SBJStructure's resolved primary names, including ordinary properties, enum cases and associated payloads. Explicit presentation overrides are still presentation-only. Source identity and ordinal/typed paths remain independent of these labels.

## Structural transactions

Direct typed bindings and local editing do not require document transactions or semantic address resolution. For live, revision-sensitive content, the optional [SBJStructure transaction contract](../../SBJStructure/Documentation/StructuralTransactions.md) provides candidate isolation, application-policy enforcement and verified commit; the host supplies persistence and the editor handles review presentation if required. This is an available foundational facility, not an assertion that existing editor bindings already invoke it. A future dependency on semantic member naming or ownership capabilities should be justified independently.
