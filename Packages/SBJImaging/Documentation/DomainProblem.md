# SBJImaging — domain problems

## The second media feature should not inherit the first one's mistakes

The portrait team delivers cropping and thumbnails; the attachment team later adds annotation of scanned notes; marketing requests richer media previews. Each team can finish its immediate task with its own resolution, cache and editing state. But a photo-edit feature is no longer disposable view code when it needs to reopen existing edits, preserve originals and produce consistent exports. Customer support inherits these cases long after the original feature team has moved on.

SBJImaging centralizes media references, presentation, editing state and rendering, including image documents that can retain a non-destructive edit representation. Shared slideshow sessions and movie thumbnail/poster workflows allow reuse across products and keep long-lived presentation independent of transient list rows. A thumbnail is not the original file; an edit description is not the rendered pixels. Agreeing on framing, crop and markup coordinates across display and export avoids having QA test several incompatible definitions of an edit. Poster replacement needs consistent cache and presentation invalidation.

The delivered experience should show the same current edit and framing in a preview and in the relevant exported rendering when they use the same edit representation. A static image view is fine for the first release. Shared infrastructure pays when several teams must preserve and render edits or preview assets, and a regression should be fixed once. Use representative media to verify round-trip state, rendering, cache invalidation and original retention where supported. Storage, permission and retention policy remain with the host; destructive export is not guaranteed reversible. Movie and slideshow features are independent capabilities, not commitments for the example app.

The examples refer to the [shared development domain](../../../Documentation/DomainExample.md). For supported interfaces and implementation details, see the [package overview](../README.md) and its detailed guides.
