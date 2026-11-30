# Architecture

References and resource integrations bridge images into shared UI and resource types. `ImageDocument` and geometry/markup values describe media and edit state, while rendering resolves transformations and editing views manage interaction. Photo viewer/menu/thumbnail and library surfaces expose media operations; movie viewers, poster cache and joining workflows are separate from still-image editing. The host owns persistent storage and access lifetime; capture, location and document services come from their respective packages.

## Package dependencies

[SBJCamera](../../SBJCamera/README.md), [SBJLocation](../../SBJLocation/README.md), [SBJLocalization](../../SBJLocalization/README.md), [SBJFileResources](../../SBJFileResources/README.md), [SBJStructure](../../SBJStructure/README.md), [SBJDocuments](../../SBJDocuments/README.md), [SBJUIVocabulary](../../SBJUIVocabulary/README.md), [SBJHelp](../../SBJHelp/README.md), [SBJTags](../../SBJTags/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
