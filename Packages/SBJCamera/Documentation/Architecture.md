# Architecture

`CameraView` is the selection facade over the system picker and AVFoundation implementation. The `Camera` protocol and `CameraFactory` separate session ownership from SwiftUI; `CameraPreview` displays the native preview. `CameraCaptureView` composes the lower-level controls, and `SystemCameraPickerView` delegates to UIKit. Both converge on `CapturedAttachment`; `CameraPickerView` converts those encoded bytes to the platform image type. Availability and permission are separate concerns. The host owns the privacy declaration, presentation and persistence; camera implementations own session state and capture. `FrontCameraFlash` is a separate caller-controlled illumination helper.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
