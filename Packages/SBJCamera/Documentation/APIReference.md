# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJCamera/Camera.swift](../Sources/SBJCamera/Camera.swift)

- `public enum CameraError: LocalizedError, Sendable` ([source](../Sources/SBJCamera/Camera.swift#L4))
- `public var errorDescription: String?` ([source](../Sources/SBJCamera/Camera.swift#L17))
- `public protocol Camera: AnyObject, Observable` ([source](../Sources/SBJCamera/Camera.swift#L52))
- `public extension Camera` ([source](../Sources/SBJCamera/Camera.swift#L75))
- `var shouldUseSimulatedFlash: Bool` ([source](../Sources/SBJCamera/Camera.swift#L78))
- `func nextCameraPosition() async throws -> CameraPosition` ([source](../Sources/SBJCamera/Camera.swift#L80))
- `func nextFlashMode() async throws -> CameraFlashMode` ([source](../Sources/SBJCamera/Camera.swift#L84))
- `public enum CameraFactory` ([source](../Sources/SBJCamera/Camera.swift#L90))
- `public static func make(simulatesFrontCameraFlash: Bool = false) -> any Camera` ([source](../Sources/SBJCamera/Camera.swift#L96))

## [SBJCamera/CameraAvailability.swift](../Sources/SBJCamera/CameraAvailability.swift)

- `public enum CameraPosition: Int, Codable, Equatable, Sendable` ([source](../Sources/SBJCamera/CameraAvailability.swift#L53))

## [SBJCamera/CameraCaptureView.swift](../Sources/SBJCamera/CameraCaptureView.swift)

- `public struct CameraCaptureView: View` ([source](../Sources/SBJCamera/CameraCaptureView.swift#L15))
- `public typealias Completion = @MainActor (CapturedAttachment?) -> Void` ([source](../Sources/SBJCamera/CameraCaptureView.swift#L16))
- `public static var isAvailable: Bool` ([source](../Sources/SBJCamera/CameraCaptureView.swift#L18))
- `public init(` ([source](../Sources/SBJCamera/CameraCaptureView.swift#L32))
- `public var body: some View` ([source](../Sources/SBJCamera/CameraCaptureView.swift#L42))

## [SBJCamera/CameraImplementation.swift](../Sources/SBJCamera/CameraImplementation.swift)

- `public enum CameraImplementation: String, Codable, Equatable, CaseIterable, Sendable` ([source](../Sources/SBJCamera/CameraImplementation.swift#L17))
- `public extension CameraImplementation` ([source](../Sources/SBJCamera/CameraImplementation.swift#L32))
- `var isAvailable: Bool` ([source](../Sources/SBJCamera/CameraImplementation.swift#L34))
- `static var availableImplementations: [CameraImplementation]` ([source](../Sources/SBJCamera/CameraImplementation.swift#L57))
- `static var preferred: CameraImplementation?` ([source](../Sources/SBJCamera/CameraImplementation.swift#L68))
- `var resolved: CameraImplementation?` ([source](../Sources/SBJCamera/CameraImplementation.swift#L86))

## [SBJCamera/CameraPickerView.swift](../Sources/SBJCamera/CameraPickerView.swift)

- `public typealias CameraPickerImage = UIImage` ([source](../Sources/SBJCamera/CameraPickerView.swift#L8))
- `public typealias CameraPickerImage = NSImage` ([source](../Sources/SBJCamera/CameraPickerView.swift#L12))
- `public struct CameraPickerView: View` ([source](../Sources/SBJCamera/CameraPickerView.swift#L21))
- `public typealias Completion = @MainActor (CameraPickerImage?) -> Void` ([source](../Sources/SBJCamera/CameraPickerView.swift#L22))
- `public static var isAvailable: Bool` ([source](../Sources/SBJCamera/CameraPickerView.swift#L24))
- `public init(` ([source](../Sources/SBJCamera/CameraPickerView.swift#L32))
- `public init(` ([source](../Sources/SBJCamera/CameraPickerView.swift#L45))
- `public var body: some View` ([source](../Sources/SBJCamera/CameraPickerView.swift#L55))

## [SBJCamera/CameraPreview.swift](../Sources/SBJCamera/CameraPreview.swift)

- `public struct CameraPreview: UIViewRepresentable` ([source](../Sources/SBJCamera/CameraPreview.swift#L14))
- `public init(camera: any Camera)` ([source](../Sources/SBJCamera/CameraPreview.swift#L17))
- `public final class Coordinator` ([source](../Sources/SBJCamera/CameraPreview.swift#L21))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJCamera/CameraPreview.swift#L29))
- `public func makeUIView(context: Context) -> UIView` ([source](../Sources/SBJCamera/CameraPreview.swift#L33))
- `public func updateUIView(_ uiView: UIView, context: Context)` ([source](../Sources/SBJCamera/CameraPreview.swift#L39))
- `public static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator)` ([source](../Sources/SBJCamera/CameraPreview.swift#L44))
- `public struct CameraPreview: NSViewRepresentable` ([source](../Sources/SBJCamera/CameraPreview.swift#L62))
- `public init(camera: any Camera)` ([source](../Sources/SBJCamera/CameraPreview.swift#L65))
- `public final class Coordinator` ([source](../Sources/SBJCamera/CameraPreview.swift#L69))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJCamera/CameraPreview.swift#L77))
- `public func makeNSView(context: Context) -> NSView` ([source](../Sources/SBJCamera/CameraPreview.swift#L81))
- `public func updateNSView(_ nsView: NSView, context: Context)` ([source](../Sources/SBJCamera/CameraPreview.swift#L87))
- `public static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator)` ([source](../Sources/SBJCamera/CameraPreview.swift#L92))
- `public struct CameraPreview: View` ([source](../Sources/SBJCamera/CameraPreview.swift#L124))
- `public init(camera: any Camera)` ([source](../Sources/SBJCamera/CameraPreview.swift#L125))
- `public var body: some View` ([source](../Sources/SBJCamera/CameraPreview.swift#L127))

## [SBJCamera/CameraView.swift](../Sources/SBJCamera/CameraView.swift)

- `public struct CameraView: View` ([source](../Sources/SBJCamera/CameraView.swift#L17))
- `public typealias Completion = @MainActor (CapturedAttachment?) -> Void` ([source](../Sources/SBJCamera/CameraView.swift#L18))
- `public static var isAvailable: Bool` ([source](../Sources/SBJCamera/CameraView.swift#L20))
- `public static var availableImplementations: [CameraImplementation]` ([source](../Sources/SBJCamera/CameraView.swift#L24))
- `public init(` ([source](../Sources/SBJCamera/CameraView.swift#L35))
- `public var body: some View` ([source](../Sources/SBJCamera/CameraView.swift#L51))

## [SBJCamera/CapturedAttachment.swift](../Sources/SBJCamera/CapturedAttachment.swift)

- `public struct CapturedAttachment: Sendable` ([source](../Sources/SBJCamera/CapturedAttachment.swift#L8))
- `public let blob: Data` ([source](../Sources/SBJCamera/CapturedAttachment.swift#L9))
- `public let utiType: String` ([source](../Sources/SBJCamera/CapturedAttachment.swift#L10))
- `public init(blob: Data, utiType: String)` ([source](../Sources/SBJCamera/CapturedAttachment.swift#L12))

## [SBJCamera/FlashAvailability.swift](../Sources/SBJCamera/FlashAvailability.swift)

- `public enum CameraFlashMode: Int, Codable, Equatable, Sendable` ([source](../Sources/SBJCamera/FlashAvailability.swift#L55))

## [SBJCamera/FrontCameraFlash.swift](../Sources/SBJCamera/FrontCameraFlash.swift)

- `public final class FrontCameraFlash` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L12))
- `public private(set) var isActive = false` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L13))
- `public init(` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L27))
- `public func perform(_ capture: @escaping @MainActor () -> Void) async` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L37))
- `public func cancel()` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L58))
- `public extension View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L72))
- `func frontCameraFlash(_ flash: FrontCameraFlash) -> some View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L73))
- `public extension View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L160))
- `func frontCameraFlash(_ flash: FrontCameraFlash) -> some View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L161))
- `public extension View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L174))
- `func frontCameraFlash(_ flash: FrontCameraFlash) -> some View` ([source](../Sources/SBJCamera/FrontCameraFlash.swift#L175))

## [SBJCamera/SBJCameraNomenclature.swift](../Sources/SBJCamera/SBJCameraNomenclature.swift)

- `public enum SBJCameraNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJCamera/SBJCameraNomenclature.swift#L5))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJCamera/SBJCameraNomenclature.swift#L6))

## [SBJCamera/SystemCameraPickerView.swift](../Sources/SBJCamera/SystemCameraPickerView.swift)

- `public struct SystemCameraPickerView: View` ([source](../Sources/SBJCamera/SystemCameraPickerView.swift#L13))
- `public typealias Completion = @MainActor (CapturedAttachment?) -> Void` ([source](../Sources/SBJCamera/SystemCameraPickerView.swift#L14))
- `public static var isAvailable: Bool` ([source](../Sources/SBJCamera/SystemCameraPickerView.swift#L16))
- `public init(` ([source](../Sources/SBJCamera/SystemCameraPickerView.swift#L27))
- `public var body: some View` ([source](../Sources/SBJCamera/SystemCameraPickerView.swift#L39))

