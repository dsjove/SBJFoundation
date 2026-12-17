# SBJFileResources — domain problems

## File access policy should not be an accidental consequence of the screen that imported a file

The portrait team adds importing from Photos or files; the rules team adds reference documents; a third developer writes an export utility. One holds an external URL indefinitely, one copies everything, and another overwrites on filename collision. Each implementation appears to work on its developer's machine. Then QA runs a sandboxed distribution build or support tries to reopen a document from last month.

SBJFileResources gives these developers shared primitives for checked file and directory wrappers, resource references, attachments, collisions, bookmarks and scoped access. A reference need not be a copy; a directory wrapper is not a regular file; a URL does not prove continuing permission. Bundled assets and user-selected resources have different ownership and lifetimes. The primitives let the company make these decisions intentionally and reuse the mechanics, rather than debug another file-access implementation for every feature.

Customers should encounter understandable, consistent collision and missing-resource behavior wherever the same access policy applies; one import screen should not silently overwrite what another one protects. Security can review how access is acquired and released; the product owner still decides copy versus reference, retention and permission policy. The library does not own the complete document lifecycle or the media editor. For an app reading bundled assets only, Foundation APIs may be sufficient. Compare the implementation and regression effort when a second import type is introduced, and test stale bookmarks, missing files, naming collisions and scope release on the actual sandboxed targets.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
