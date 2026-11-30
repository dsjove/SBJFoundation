# SBJImaging

Build media features without repeating image resolution, editing, movie-poster extraction or thumbnail caching. The package integrates capture, file access and common UI, while the host retains control of storage and permissions. Choose a media reference or viewer for presentation, a photo editor for edits, or an image document to preserve non-destructive state.

## Example

```swift
import SBJImaging

let icon = ImageReference.system("photo")
let picture = ImageReference.file(imageURL)
```

`imageURL` is a file URL supplied by the host.

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)
