# Architecture

Public SwiftUI entry points accept a mutable structural value and a session presentation model. Traversal/projectors convert shared metadata to editor rows; dispatch selects controls using type, configuration and registry overrides. Bindings and collection actions change model values through the available structural operations. Layout, accessibility, focus, search, expansion and issue navigation are presentation responsibilities. Shared nomenclature and domain validation remain in lower packages; report/help integration delegates to their respective packages.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJLayout](../../SBJLayout/README.md), [SBJHelp](../../SBJHelp/README.md), [SBJStructuredReport](../../SBJStructuredReport/README.md)

See [Public interfaces](PublicInterfaces.md) for usage.

## Reusable lower-layer services

Binding erasure and parsed text draft state come from SBJUIVocabulary. Numeric editing formatters, runtime case discovery and collision-safe collection replacement come from SBJLocalization. Measurement-system unit filtering and structural mutation semantics come from SBJStructure. The editor owns control choice, draft lifetime and commit policy, not the generic primitives.

Editor labels consume SBJStructure's resolved primary names, including ordinary properties, enum cases and associated payloads. Explicit presentation overrides are still presentation-only. Source identity and ordinal/typed paths remain independent of these labels.

## Structural transactions

Direct typed bindings and local editing remain the default. An application can use its own detached candidate and review workflow around this editor; the editor does not change that host policy.

For a live graph, opt into prospective automatic transactions. The editor projects the same structural field and collection metadata without detaching the graph. A graph link is navigable even when immutable (select read-only properties in traversal options). Command controls are exposed only for eligible reference-owned writable properties. On Apply, the editor delegates to the [SBJStructure prospective transaction](../../SBJStructure/Documentation/StructuralTransactions.md): the property constraint and owner precheck run before a setter, with the host revision and automatic authorization. The editor owns draft presentation and error feedback, not a second validation or transaction engine. No rollback or device feedback confirmation is implied.

The revision must account for replacement or removal of a live owner and other relevant state. A command retains the revision under which it was presented; it is not silently retried at a new revision. Collections, optional compound links, and enum payloads can be traversed without exposing collection replacement, insertion, deletion, reordering, or case changes as live commands. The live mode never invokes custom root-binding or line-item overrides to bypass the transaction. Unsupported write operands are read-only. The changed-only baseline is not available in live mode.

Property overlays are declared in SBJStructure, not in editor or semantic-address metadata. The editor uses the read operand for the displayed value and the write operand's typed metadata for its command control. See [Traversal and rendering](TraversalAndRendering.md).
