# Architecture

Compiler macros generate typed structural descriptors for accessible stored and computed properties. The macro plugin and SwiftSyntax support are compile-time components; the runtime uses descriptor/key-path metadata for traversal, value operations, validation, comparison, construction and source encoding. Domain semantics come from SBJLocalization. Codable value models (Foundation, units, colors, fonts) can be used independently of the macro. Search and traversal provide reusable operations for editor, report and assistant consumers without depending on their presentation layers.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.

## Collection ownership

Generic ordering and collision-safe replacement are supplied by SBJLocalization. Structural collection operations add typed member resolution, default construction, replacement calculation and structural error reporting; they do not own independent generic collection mutation algorithms.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.
