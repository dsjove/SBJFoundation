# MovieViewer poster workflows — Phase 2

`MovieViewerOptions.posterMode` selects exactly one of `.none`, `.frameSelection`, `.embeddedArtwork`. The latter is the default. Playback color adjustments are independently configurable. Frame selection uses PhotoMenu, not dedicated timestamp buttons.

In frame-selection mode, the menu exposes Current Frame, Edit, View, Share, Clear. The current frame captures its timestamp before loading, and uses the previously saved edit recipe. Edit loads the original saved frame; View and Share load its rendered result. Clear removes time and edits. A missing handler or an instruction to embed is an error in frame-selection mode. The viewer publishes its saved state after the callback returns false (handled). No movie-file writes occur for casting edits.

`PhotoMenuEditableImage` is a main-actor protocol exposing original resource, edits and asynchronous save. `PhotoMenuEditableSource` supplies additional editing sessions, e.g. Current Frame. Existing binding and deferred resource paths retain their flattened or image-document behavior. The caller owns read/clear via the resource source; the edit session owns its commit.

`getPosterFrame` and `setPosterFrame` only extract/encode/embed. `renderPhotoEdits(_:geometry:color:fitting:)` independently renders an image and sizes it after geometry. Casting markup is disabled because the persisted recipe has no markup member.
