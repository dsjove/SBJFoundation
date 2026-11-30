# Architecture

Two independent persistence paths share the goal of centralizing Apple storage boilerplate. File-package clients implement `PackageDocument` and a snapshot; `PackageDocumentLibrary` orchestrates catalog, canonical live identity, sessions, coordinated access, monitoring and conflicts. UIKit and coordinated backends hide OS differences. Attachments and export services support the package workflow. SwiftData clients use `CoreDataStorage`, context/model lifecycle extensions, logical-root resolution, recovery archives and remote-change observation; the app owns schemas and business reconciliation policy. Resource access primitives come from SBJFileResources.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
