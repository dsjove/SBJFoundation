# Architecture

Resource representation (`SBJResourceContent`), access (`SecurityScopedFileURL`, `ScopedDirectory`) and reference (`SBJBundledContentReference`, bookmarks) are distinct. Deferred resource sources abstract loading/saving; attachments build on URL and content primitives without assuming a persistence technology. Naming, URL/UTType and defaults helpers are independent services. Coordinated access and file-version resolution are file primitives here; document identity, conflict policy and native share presentation are higher-layer concerns.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
