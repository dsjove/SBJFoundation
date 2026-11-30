# Architecture

Small SwiftUI views and modifiers compose semantic symbols, labels and values from SBJLocalization and SBJStructure. Fields, menus, buttons, color/font adapters and appearance supply reusable presentation behavior. Attachments use SBJFileResources contracts; sharing wraps native activity, document preview/export and messaging UI. Neither document lifecycle nor domain meaning is owned here. Higher-level feature packages compose these components rather than duplicate native presentation adapters.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.

## Input infrastructure

Type-erased bindings retain the exact underlying type for heterogeneous UI dispatch. Parsed text drafts preserve incomplete or invalid user input independently of model values. Parsing and formatting policy can be supplied by SBJLocalization or the host; these components do not depend on generated editor metadata.
