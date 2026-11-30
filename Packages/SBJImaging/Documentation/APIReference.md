# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJImaging/Documents/ImageDocument.swift](../Sources/SBJImaging/Documents/ImageDocument.swift)

- `public struct ImageTags: Codable, Equatable, @unchecked Sendable` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L25))
- `public var tags: [TagCodableValue<String>]` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L26))
- `public init(tags: [TagCodableValue<String>] = [])` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L28))
- `public struct SBJImageDocument: Sendable, Equatable` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L33))
- `public static let formatIdentifier = "com.softwarebyjove.image-document"` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L36))
- `public static let packageExtension = "sbjimage"` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L37))
- `public static var contentType: UTType` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L39))
- `public struct RenderCache: OptionSet, Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L48))
- `public let rawValue: UInt8` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L49))
- `public init(rawValue: UInt8)` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L51))
- `public static let thumbnail = Self(rawValue: 1 << 0)` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L56))
- `public static let rendered = Self(rawValue: 1 << 1)` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L59))
- `public static let all: Self = [.thumbnail, .rendered]` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L62))
- `public var location: CLLocation?` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L66))
- `public var tags: ImageTags` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L67))
- `public var displayName: String` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L72))
- `public init(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L84))
- `public init(fileURL: URL) throws` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L101))
- `public static func thumbnailURL(in fileURL: URL) -> URL?` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L111))
- `public static func thumbnailImage(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L127))
- `public static func renderedImage(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L168))
- `public init(resourceContent: SBJResourceContent) throws` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L201))
- `public enum Error: Swift.Error` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L208))
- `public func thumbnailImage(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L388))
- `public func renderedImage(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L399))
- `public func write(to url: URL) throws` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L419))
- `public func resourceContent(contentType: UTType = Self.contentType) -> SBJResourceContent?` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L427))
- `public extension SBJResourceContent` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L629))
- `func preservingImageEdits(` ([source](../Sources/SBJImaging/Documents/ImageDocument.swift#L633))

## [SBJImaging/Documents/PhotoEditResult.swift](../Sources/SBJImaging/Documents/PhotoEditResult.swift)

- `public struct PhotoEditResult: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L7))
- `public var displayName: String` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L8))
- `public var description: String` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L9))
- `public var geometry: PhotoEditGeometry` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L10))
- `public var color: PhotoColorAdjustments` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L11))
- `public var markup: PhotoMarkup?` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L12))
- `public init(` ([source](../Sources/SBJImaging/Documents/PhotoEditResult.swift#L14))

## [SBJImaging/Documents/PhotoMarkup+Nomenclature.swift](../Sources/SBJImaging/Documents/PhotoMarkup+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Documents/PhotoMarkup+Nomenclature.swift#L4))

## [SBJImaging/Documents/PhotoMarkup.swift](../Sources/SBJImaging/Documents/PhotoMarkup.swift)

- `public struct PhotoMarkup: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L11))
- `public var data: Data` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L12))
- `public var contentTypeIdentifier: String` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L13))
- `public var canvasSize: PhotoMarkupCanvasSize` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L14))
- `public var coordinateSpace: PhotoMarkupCoordinateSpace` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L15))
- `public init(` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L17))
- `public init(` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L34))
- `public var contentType: UTType?` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L47))
- `public extension PhotoMarkup` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L52))
- `static let pencilKitContentTypeIdentifier = "com.softwarebyjove.pencilkit-drawing"` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L53))
- `init(` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L55))
- `var pencilKitDrawing: PKDrawing?` ([source](../Sources/SBJImaging/Documents/PhotoMarkup.swift#L68))

## [SBJImaging/Documents/PhotoMarkupCanvasSize+Nomenclature.swift](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize+Nomenclature.swift#L4))

## [SBJImaging/Documents/PhotoMarkupCanvasSize.swift](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift)

- `public struct PhotoMarkupCanvasSize: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L14))
- `public var width: Double` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L16))
- `public var height: Double` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L18))
- `public init(width: Double, height: Double)` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L20))
- `public init(_ size: CGSize)` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L25))
- `public var cgSize: CGSize` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCanvasSize.swift#L30))

## [SBJImaging/Documents/PhotoMarkupCoordinateSpace+Nomenclature.swift](../Sources/SBJImaging/Documents/PhotoMarkupCoordinateSpace+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCoordinateSpace+Nomenclature.swift#L4))

## [SBJImaging/Documents/PhotoMarkupCoordinateSpace.swift](../Sources/SBJImaging/Documents/PhotoMarkupCoordinateSpace.swift)

- `public enum PhotoMarkupCoordinateSpace: String, Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Documents/PhotoMarkupCoordinateSpace.swift#L14))

## [SBJImaging/Editing/ImageEnhancementControls.swift](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift)

- `public struct ImageEnhancementControls: View` ([source](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift#L5))
- `@Binding public var adjustments: PhotoColorAdjustments` ([source](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift#L6))
- `@Binding public var isEnabled: Bool` ([source](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift#L7))
- `public init(adjustments: Binding<PhotoColorAdjustments>, isEnabled: Binding<Bool>)` ([source](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift#L9))
- `public var body: some View` ([source](../Sources/SBJImaging/Editing/ImageEnhancementControls.swift#L14))

## [SBJImaging/Editing/PhotoCropOption+Nomenclature.swift](../Sources/SBJImaging/Editing/PhotoCropOption+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Editing/PhotoCropOption+Nomenclature.swift#L4))

## [SBJImaging/Editing/PhotoCropOption.swift](../Sources/SBJImaging/Editing/PhotoCropOption.swift)

- `public enum PhotoCropOption: Codable, Hashable, Sendable, Identifiable` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L7))
- `public var id: String` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L14))
- `public var title: String` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L24))
- `public static let fourThree: Self = .ratio(width: 4, height: 3)` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L48))
- `public static let threeTwo: Self = .ratio(width: 3, height: 2)` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L49))
- `public static let sixteenNine: Self = .ratio(width: 16, height: 9)` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L50))
- `public static let fourFive: Self = .ratio(width: 4, height: 5)` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L51))
- `public static let fiveSeven: Self = .ratio(width: 5, height: 7)` ([source](../Sources/SBJImaging/Editing/PhotoCropOption.swift#L52))

## [SBJImaging/Editing/PhotoEditor.swift](../Sources/SBJImaging/Editing/PhotoEditor.swift)

- `public extension SBJBundledContentReference` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L20))
- `static var imageEditHelp: SBJBundledContentReference` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L21))
- `public struct PhotoEditor: View` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L32))
- `public init?(` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L62))
- `public init?(` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L99))
- `public init?(` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L140))
- `public var body: some View` ([source](../Sources/SBJImaging/Editing/PhotoEditor.swift#L165))

## [SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L7))
- `public static let cropOptionsNomenclature = #SBJAutoNomenclature(summary: "Crop modes offered by the photo editor.",` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L8))
- `public static let initialCropNomenclature = #SBJAutoNomenclature(summary: "Preferred starting crop when more than one crop mode is available.",` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L11))
- `public static let allowsQuarterTurnRotationNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L14))
- `public static let allowsFreeRotationNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L19))
- `public static let allowsMirrorNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L24))
- `public static let framingConstraintNomenclature = #SBJAutoNomenclature(summary: "Controls how an uncropped image may move relative to the editor frame.",` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L29))
- `public static let maximumMagnificationNomenclature = #SBJAutoNomenclature(summary: "Largest user zoom relative to the minimum legal image scale.",` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L32))
- `public static let renderCropGhostNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L35))
- `public static let allowsNoneFramingNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L40))
- `public static let allowsMarkupNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L45))
- `public static let allowsShareNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions+Nomenclature.swift#L50))

## [SBJImaging/Editing/PhotoEditorOptions.swift](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift)

- `public struct PhotoEditorOptions: Codable, Equatable, Sendable, Hashable` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L7))
- `public var cropOptions: [PhotoCropOption]` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L8))
- `public var initialCrop: PhotoCropOption` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L9))
- `public var allowsQuarterTurnRotation: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L10))
- `public var allowsFreeRotation: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L11))
- `public var allowsMirror: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L12))
- `public var framingConstraint: PhotoFramingConstraint` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L13))
- `public var allowsNoneFraming: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L14))
- `public var maximumMagnification: Double` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L16))
- `public var renderCropGhost: Double` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L19))
- `public var allowsMarkup: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L20))
- `public var allowsShare: Bool` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L21))
- `public init(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L23))
- `public static let portrait = PhotoEditorOptions(` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L51))
- `public static let 'default' = PhotoEditorOptions()` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L56))
- `public var availableMirrorAxes: Set<PhotoMirrorAxis>` ([source](../Sources/SBJImaging/Editing/PhotoEditorOptions.swift#L89))

## [SBJImaging/Editing/PhotoFramingConstraint+Nomenclature.swift](../Sources/SBJImaging/Editing/PhotoFramingConstraint+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Editing/PhotoFramingConstraint+Nomenclature.swift#L4))

## [SBJImaging/Editing/PhotoFramingConstraint.swift](../Sources/SBJImaging/Editing/PhotoFramingConstraint.swift)

- `public enum PhotoFramingConstraint: Codable, Equatable, Sendable, Hashable` ([source](../Sources/SBJImaging/Editing/PhotoFramingConstraint.swift#L8))

## [SBJImaging/Editing/PhotoMirrorAxis+Nomenclature.swift](../Sources/SBJImaging/Editing/PhotoMirrorAxis+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Editing/PhotoMirrorAxis+Nomenclature.swift#L4))

## [SBJImaging/Editing/PhotoMirrorAxis.swift](../Sources/SBJImaging/Editing/PhotoMirrorAxis.swift)

- `public enum PhotoMirrorAxis: String, Codable, Equatable, Sendable, Hashable` ([source](../Sources/SBJImaging/Editing/PhotoMirrorAxis.swift#L8))

## [SBJImaging/Geometry/NormalizedPhotoOffset+Nomenclature.swift](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset+Nomenclature.swift#L7))
- `public static let xNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset+Nomenclature.swift#L8))
- `public static let yNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset+Nomenclature.swift#L15))

## [SBJImaging/Geometry/NormalizedPhotoOffset.swift](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift)

- `public struct NormalizedPhotoOffset: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift#L8))
- `public var x: Double = 0` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift#L9))
- `public var y: Double = 0` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift#L10))
- `public init(x: Double = 0, y: Double = 0)` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift#L12))
- `public static let zero = Self()` ([source](../Sources/SBJImaging/Geometry/NormalizedPhotoOffset.swift#L13))

## [SBJImaging/Geometry/PhotoColorAdjustments+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoColorAdjustments+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments+Nomenclature.swift#L4))

## [SBJImaging/Geometry/PhotoColorAdjustments.swift](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift)

- `public struct PhotoColorAdjustments: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L17))
- `public var exposure: Double = 0       // EV, -2...2` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L19))
- `public var shadows: Double = 0        // -1...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L21))
- `public var highlights: Double = 0     // -1...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L23))
- `public var contrast: Double = 0       // -1...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L25))
- `public var saturation: Double = 0     // -1...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L27))
- `public var detail: Double = 0         // 0...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L29))
- `public var noiseReduction: Double = 0 // 0...1` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L31))
- `public init()` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L33))
- `public var isNeutral: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L36))
- `public static var dark: Self` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L37))
- `public static var faded: Self` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L41))
- `public static var grainy: Self` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L45))
- `public init(from decoder: Decoder) throws` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L53))
- `public func applying(to source: CIImage) -> CIImage` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L66))
- `public func applying(to image: CGImage, context: CIContext = CIContext()) -> CGImage?` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L102))
- `public func applying(to image: SBJImage, context: CIContext = CIContext()) -> SBJImage?` ([source](../Sources/SBJImaging/Geometry/PhotoColorAdjustments.swift#L110))

## [SBJImaging/Geometry/PhotoCropState+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoCropState+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoCropState+Nomenclature.swift#L7))
- `public static let optionNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/PhotoCropState+Nomenclature.swift#L12))
- `public static let freeAspectRatioNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/PhotoCropState+Nomenclature.swift#L19))
- `public static let swapsDimensionsNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/PhotoCropState+Nomenclature.swift#L26))

## [SBJImaging/Geometry/PhotoCropState.swift](../Sources/SBJImaging/Geometry/PhotoCropState.swift)

- `public struct PhotoCropState: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L8))
- `public var option: PhotoCropOption` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L9))
- `public var freeAspectRatio: Double` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L11))
- `public var swapsDimensions: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L12))
- `public init(option: PhotoCropOption, sourceSize: CGSize, swapsDimensions: Bool = false)` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L14))
- `public init(option: PhotoCropOption, freeAspectRatio: Double, swapsDimensions: Bool = false)` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L17))
- `public init(from decoder: Decoder) throws` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L22))
- `public mutating func select(_ option: PhotoCropOption)` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L29))
- `public mutating func setDimensionsSwapped(_ isSwapped: Bool)` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L33))
- `public mutating func resizeFreeCrop(to aspectRatio: Double)` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L37))
- `public mutating func prepareForEditing(` ([source](../Sources/SBJImaging/Geometry/PhotoCropState.swift#L41))

## [SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L7))
- `public static let cropNomenclature = #SBJAutoNomenclature(summary: "Crop selection and crop-specific geometry.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L8))
- `public static let placementNomenclature = #SBJAutoNomenclature(summary: "Normalized pan position of the image within the edit frame.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L11))
- `public static let magnificationNomenclature = #SBJAutoNomenclature(summary: "User zoom relative to the minimum scale required by the current framing policy.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L16))
- `public static let rotationNomenclature = #SBJAutoNomenclature(summary: "Quarter-turn and straighten rotation state.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L21))
- `public static let mirrorNomenclature = #SBJAutoNomenclature(summary: "Horizontal and vertical mirror state.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L24))
- `public static let perspectiveNomenclature = #SBJAutoNomenclature(summary: "Reserved perspective correction state.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L27))
- `public static let skewNomenclature = #SBJAutoNomenclature(summary: "Reserved horizontal and vertical skew state.",` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry+Nomenclature.swift#L30))

## [SBJImaging/Geometry/PhotoEditGeometry.swift](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift)

- `public struct PhotoEditGeometry: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L7))
- `public var crop: PhotoCropState` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L8))
- `public var placement: NormalizedPhotoOffset = .zero` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L9))
- `public var magnification: Double = 1` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L11))
- `public var rotation = PhotoRotation()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L12))
- `public var mirror = PhotoMirrorState()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L13))
- `public var perspective = PhotoPerspective.identity` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L14))
- `public var skew = PhotoSkew.identity` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L15))
- `public init(crop: PhotoCropState, placement: NormalizedPhotoOffset = .zero, magnification: Double = 1, rotation: PhotoRotation = .init(), mirror: PhotoMirrorState = .init(), perspective: PhotoPerspective = .identity, skew: PhotoSkew = .identity)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L17))
- `public init(from decoder: Decoder) throws` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L22))
- `public mutating func resetPreservingCrop()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L33))
- `public mutating func prepareForEditing(` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L41))
- `public mutating func selectCrop(_ option: PhotoCropOption)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L51))
- `public mutating func setCropDimensionsSwapped(_ isSwapped: Bool)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L56))
- `public mutating func resizeFreeCrop(to aspectRatio: Double)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L61))
- `public mutating func setPlacement(_ placement: NormalizedPhotoOffset)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L66))
- `public mutating func setMagnification(_ magnification: Double, maximum: Double)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L70))
- `public func constrained(` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L75))
- `public func panned(` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L97))
- `public func magnified(` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L127))
- `public mutating func resetPlacementAndMagnification()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L144))
- `public mutating func rotate(clockwise: Bool)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L149))
- `public mutating func setFineRotation(_ degrees: Double)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L153))
- `public mutating func resetRotation()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L157))
- `public mutating func resetStraighten()` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L161))
- `public mutating func toggleMirror(_ axis: PhotoMirrorAxis)` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L165))
- `public var hasPlacementOrMagnificationEdits: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L170))
- `public var hasStraightenEdit: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L175))
- `public var editComparisonValue: Self` ([source](../Sources/SBJImaging/Geometry/PhotoEditGeometry.swift#L180))

## [SBJImaging/Geometry/PhotoMirrorState+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoMirrorState+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState+Nomenclature.swift#L7))
- `public static let horizontalNomenclature = #SBJAutoNomenclature(summary: "Whether the image is mirrored left-to-right.",` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState+Nomenclature.swift#L8))
- `public static let verticalNomenclature = #SBJAutoNomenclature(summary: "Whether the image is mirrored top-to-bottom.",` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState+Nomenclature.swift#L13))

## [SBJImaging/Geometry/PhotoMirrorState.swift](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift)

- `public struct PhotoMirrorState: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift#L8))
- `public var horizontal = false` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift#L9))
- `public var vertical = false` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift#L10))
- `public init(horizontal: Bool = false, vertical: Bool = false)` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift#L11))
- `public mutating func toggle(_ axis: PhotoMirrorAxis)` ([source](../Sources/SBJImaging/Geometry/PhotoMirrorState.swift#L12))

## [SBJImaging/Geometry/PhotoPerspective+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoPerspective+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective+Nomenclature.swift#L4))

## [SBJImaging/Geometry/PhotoPerspective.swift](../Sources/SBJImaging/Geometry/PhotoPerspective.swift)

- `public struct PhotoPerspective: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L10))
- `public struct Point: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L11))
- `public var topLeft: Point; public var topRight: Point; public var bottomLeft: Point; public var bottomRight: Point` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L12))
- `public init(topLeft: Point = .init(x: 0, y: 0), topRight: Point = .init(x: 1, y: 0), bottomLeft: Point = .init(x: 0, y: 1), bottomRight: Point = .init(x: 1, y: 1))` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L13))
- `public static let identity = Self()` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L14))
- `public var isIdentity: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoPerspective.swift#L16))

## [SBJImaging/Geometry/PhotoRotation+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoRotation+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoRotation+Nomenclature.swift#L7))
- `public static let quarterTurnsNomenclature = #SBJAutoNomenclature(summary: "Number of 90-degree clockwise rotations, normalized to zero through three.",` ([source](../Sources/SBJImaging/Geometry/PhotoRotation+Nomenclature.swift#L8))
- `public static let fineDegreesNomenclature = SBJNomenclature(` ([source](../Sources/SBJImaging/Geometry/PhotoRotation+Nomenclature.swift#L13))

## [SBJImaging/Geometry/PhotoRotation.swift](../Sources/SBJImaging/Geometry/PhotoRotation.swift)

- `public struct PhotoRotation: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L8))
- `public var quarterTurns: Int = 0` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L9))
- `public var fineDegrees: Double = 0` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L11))
- `public init(quarterTurns: Int = 0, fineDegrees: Double = 0)` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L13))
- `public var degrees: Double` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L15))
- `public mutating func rotate(clockwise: Bool)` ([source](../Sources/SBJImaging/Geometry/PhotoRotation.swift#L16))

## [SBJImaging/Geometry/PhotoSkew+Nomenclature.swift](../Sources/SBJImaging/Geometry/PhotoSkew+Nomenclature.swift)

- `public var presentedValue: String` ([source](../Sources/SBJImaging/Geometry/PhotoSkew+Nomenclature.swift#L4))

## [SBJImaging/Geometry/PhotoSkew.swift](../Sources/SBJImaging/Geometry/PhotoSkew.swift)

- `public struct PhotoSkew: Codable, Equatable, Sendable` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L10))
- `public var horizontalDegrees: Double` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L11))
- `public var verticalDegrees: Double` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L12))
- `public init(horizontalDegrees: Double = 0, verticalDegrees: Double = 0)` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L13))
- `public static let identity = Self()` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L14))
- `public var isIdentity: Bool` ([source](../Sources/SBJImaging/Geometry/PhotoSkew.swift#L16))

## [SBJImaging/Integrations/CLLocation+Image.swift](../Sources/SBJImaging/Integrations/CLLocation+Image.swift)

- `public convenience init?(gpsMetadata: [String: Any]?)` ([source](../Sources/SBJImaging/Integrations/CLLocation+Image.swift#L5))
- `public convenience init?(image data: Data)` ([source](../Sources/SBJImaging/Integrations/CLLocation+Image.swift#L114))
- `public var gpsMetadata: [String: Any]` ([source](../Sources/SBJImaging/Integrations/CLLocation+Image.swift#L124))
- `public func injectInto(image data: Data, override: Bool = false) -> Data` ([source](../Sources/SBJImaging/Integrations/CLLocation+Image.swift#L158))

## [SBJImaging/Integrations/Image+ImageReference.swift](../Sources/SBJImaging/Integrations/Image+ImageReference.swift)

- `public extension Image` ([source](../Sources/SBJImaging/Integrations/Image+ImageReference.swift#L12))
- `init(_ reference: ImageReference)` ([source](../Sources/SBJImaging/Integrations/Image+ImageReference.swift#L13))

## [SBJImaging/Integrations/Label+ImageReference.swift](../Sources/SBJImaging/Integrations/Label+ImageReference.swift)

- `public extension Label where Title == Text, Icon == Image` ([source](../Sources/SBJImaging/Integrations/Label+ImageReference.swift#L3))
- `init(_ title: LocalizedStringKey, image: ImageReference)` ([source](../Sources/SBJImaging/Integrations/Label+ImageReference.swift#L4))
- `init(_ title: String, image: ImageReference)` ([source](../Sources/SBJImaging/Integrations/Label+ImageReference.swift#L7))

## [SBJImaging/Integrations/SBJImageSymbology.swift](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift)

- `public enum SBJImageSymbology: SBJSymbolSet` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L10))
- `public static let all: [String: SBJSymbol] = [` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L11))
- `public enum SBJImageNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L44))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L45))
- `public extension SBJHelpConfiguration` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L229))
- `static var imageHelp: Self` ([source](../Sources/SBJImaging/Integrations/SBJImageSymbology.swift#L231))

## [SBJImaging/Integrations/SBJResourceContent+Image.swift](../Sources/SBJImaging/Integrations/SBJResourceContent+Image.swift)

- `public extension SBJResourceContent` ([source](../Sources/SBJImaging/Integrations/SBJResourceContent+Image.swift#L12))
- `var sbjImage: SBJImage?` ([source](../Sources/SBJImaging/Integrations/SBJResourceContent+Image.swift#L14))

## [SBJImaging/Integrations/SBJSelectionMenu+ImageReference.swift](../Sources/SBJImaging/Integrations/SBJSelectionMenu+ImageReference.swift)

- `public extension SBJSelectionMenu` ([source](../Sources/SBJImaging/Integrations/SBJSelectionMenu+ImageReference.swift#L5))
- `init(` ([source](../Sources/SBJImaging/Integrations/SBJSelectionMenu+ImageReference.swift#L6))

## [SBJImaging/Library/PhotoLibrary.swift](../Sources/SBJImaging/Library/PhotoLibrary.swift)

- `public protocol PhotoImport: Sendable` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L10))
- `public enum PhotoSaveResult: Sendable, CustomStringConvertible` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L15))
- `public var description: String` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L33))
- `public enum PhotoLibrary` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L54))
- `public static func savePhoto(photo: any PhotoImport) async -> PhotoSaveResult` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L55))
- `public static func savePhoto(photos: [any PhotoImport]) async -> PhotoSaveResult` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L59))
- `public static var isAuthorized: Bool?` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L77))
- `public static func savePhoto(content: SBJResourceContent, filename: String) async -> PhotoSaveResult` ([source](../Sources/SBJImaging/Library/PhotoLibrary.swift#L83))

## [SBJImaging/Movies/CachedPosterThumbnail.swift](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift)

- `public struct CachedPosterThumbnail: View` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L8))
- `public let url: URL` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L9))
- `public let time: TimeInterval?` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L10))
- `public let cache: PosterFrameCache` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L11))
- `public let onPreview: (PosterFrameCache.Key) -> Void` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L12))
- `public init(url: URL, time: TimeInterval?, cache: PosterFrameCache,` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L22))
- `public init(url: URL, time: Binding<TimeInterval?>, cache: PosterFrameCache,` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L42))
- `public var body: some View` ([source](../Sources/SBJImaging/Movies/CachedPosterThumbnail.swift#L75))

## [SBJImaging/Movies/ImageSlideshow.swift](../Sources/SBJImaging/Movies/ImageSlideshow.swift)

- `public struct ImageSlideshow: View` ([source](../Sources/SBJImaging/Movies/ImageSlideshow.swift#L10))
- `public init(` ([source](../Sources/SBJImaging/Movies/ImageSlideshow.swift#L26))
- `public init(images: [CGImage], titles: [String] = [], onClose: @escaping () -> Void =` ([source](../Sources/SBJImaging/Movies/ImageSlideshow.swift#L40))
- `public var body: some View` ([source](../Sources/SBJImaging/Movies/ImageSlideshow.swift#L49))

## [SBJImaging/Movies/ImageSlideshowStore.swift](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift)

- `public final class ImageSlideshowStore` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L9))
- `public let sceneID: String` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L11))
- `public init(sceneID: String)` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L13))
- `public struct Session` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L17))
- `public let count: Int` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L18))
- `public let slideTitle: (Int) -> String` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L19))
- `public let fetchImage: @MainActor (Int) async -> CGImage?` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L20))
- `public init(` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L22))
- `public private(set) var sessions: [UUID: Session] = [:]` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L33))
- `public private(set) var sheetID: UUID?` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L35))
- `public func presentSheet(_ id: UUID)` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L37))
- `public func open(` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L41))
- `public func open(images: [CGImage], titles: [String] = []) -> UUID` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L53))
- `public func close(_ id: UUID)` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L61))
- `public struct SlideshowWindowContent: View` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L68))
- `public init(id: UUID, session: ImageSlideshowStore.Session, store: ImageSlideshowStore)` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L73))
- `public var body: some View` ([source](../Sources/SBJImaging/Movies/ImageSlideshowStore.swift#L80))

## [SBJImaging/Movies/MovieAppendWorkflow.swift](../Sources/SBJImaging/Movies/MovieAppendWorkflow.swift)

- `public enum MovieAppendWorkflow` ([source](../Sources/SBJImaging/Movies/MovieAppendWorkflow.swift#L8))
- `public enum Error: LocalizedError` ([source](../Sources/SBJImaging/Movies/MovieAppendWorkflow.swift#L9))
- `public var errorDescription: String?` ([source](../Sources/SBJImaging/Movies/MovieAppendWorkflow.swift#L13))
- `public static func append(to movie: URL, additionalFiles: [URL],` ([source](../Sources/SBJImaging/Movies/MovieAppendWorkflow.swift#L26))

## [SBJImaging/Movies/MovieFolderJoiner.swift](../Sources/SBJImaging/Movies/MovieFolderJoiner.swift)

- `public enum MovieFolderJoiner` ([source](../Sources/SBJImaging/Movies/MovieFolderJoiner.swift#L12))
- `public enum JoinError: LocalizedError` ([source](../Sources/SBJImaging/Movies/MovieFolderJoiner.swift#L13))
- `public var errorDescription: String?` ([source](../Sources/SBJImaging/Movies/MovieFolderJoiner.swift#L21))
- `public static func join(directory: URL,` ([source](../Sources/SBJImaging/Movies/MovieFolderJoiner.swift#L70))

## [SBJImaging/Movies/MovieJoinCoordinator.swift](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift)

- `public final class MovieJoinCoordinator` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L8))
- `public private(set) var isJoiningMovies = false` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L9))
- `public private(set) var joinMovieProgress: String?` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L10))
- `public var joinMovieError: String?` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L12))
- `public func prepareSelection()` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L14))
- `public init()` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L16))
- `public func append(movieName: String,` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L20))
- `public func start(source: URL)` ([source](../Sources/SBJImaging/Movies/MovieJoinCoordinator.swift#L41))

## [SBJImaging/Movies/MovieViewer.swift](../Sources/SBJImaging/Movies/MovieViewer.swift)

- `public struct MovieViewerOptions: Sendable, Equatable` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L233))
- `public var allowsFrameSelection: Bool` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L234))
- `public var allowsEmbeddedPosterEditing: Bool` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L235))
- `public var allowsColorAdjustments: Bool` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L236))
- `public var allowsImageTools: Bool` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L237))
- `public init(allowsFrameSelection: Bool = true,` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L239))
- `public enum MoviePosterAction` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L252))
- `public typealias MoviePosterHandler = @MainActor (MoviePosterAction) async throws -> Bool` ([source](../Sources/SBJImaging/Movies/MovieViewer.swift#L261))

## [SBJImaging/Movies/MovieViewerPresentation.swift](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift)

- `public struct MovieViewerSheet: Identifiable` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L9))
- `public let id: UUID` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L10))
- `public struct MediaOpenRequest: Identifiable` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L15))
- `public let id = UUID()` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L16))
- `public let title: String` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L17))
- `public let file: ScopedFile` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L18))
- `public let initialTime: TimeInterval?` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L19))
- `public let options: MovieViewerOptions` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L20))
- `public let setPoster: MoviePosterHandler?` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L21))
- `public init(` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L23))
- `public final class MovieViewerSessions` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L51))
- `public static let sceneID = "movie-viewer"` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L52))
- `public init()` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L56))
- `public struct MovieViewerSessionContent: View` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L106))
- `public init(id: UUID, sessions: MovieViewerSessions)` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L111))
- `public var body: some View` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L116))
- `public func movieViewer(_ request: Binding<MediaOpenRequest?>, sessions: MovieViewerSessions) -> some View` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L259))
- `public func movieViewer(_ url: Binding<URL?>, sessions: MovieViewerSessions) -> some View` ([source](../Sources/SBJImaging/Movies/MovieViewerPresentation.swift#L265))

## [SBJImaging/Movies/PosterFrame.swift](../Sources/SBJImaging/Movies/PosterFrame.swift)

- `public extension Notification.Name` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L11))
- `static let sbjPosterFrameDidChange = Notification.Name("SBJImaging.posterFrameDidChange")` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L12))
- `public enum PosterFrameReadError: LocalizedError` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L36))
- `public var errorDescription: String?` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L42))
- `public enum MissingPosterBehavior: Hashable, Sendable` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L54))
- `public func getPosterFrame(` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L71))
- `public func hasPosterFrame(from url: URL) async throws -> Bool` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L130))
- `public enum PosterFrameWriteResult` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L345))
- `public enum PosterFrameWriteError: LocalizedError` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L349))
- `public var errorDescription: String?` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L353))
- `public func setPosterFrame(` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L373))
- `public func setPosterFrame(` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L396))
- `public func clearPosterFrame(from url: URL) async throws` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L482))
- `public enum PosterFrameWriteResult` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L605))
- `public enum PosterFrameWriteError: LocalizedError` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L607))
- `public var errorDescription: String?` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L609))
- `public func clearPosterFrame(from url: URL) async throws` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L612))
- `public func setPosterFrame(from url: URL, at time: TimeInterval) async throws -> PosterFrameWriteResult` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L617))
- `public func setPosterFrame(from url: URL, image: CGImage) async throws -> PosterFrameWriteResult` ([source](../Sources/SBJImaging/Movies/PosterFrame.swift#L622))

## [SBJImaging/Movies/PosterFrameCache.swift](../Sources/SBJImaging/Movies/PosterFrameCache.swift)

- `public final class PosterFrameCache` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L8))
- `public final class Key: NSObject` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L9))
- `public let url: URL` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L10))
- `public let time: TimeInterval?` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L11))
- `public let revision: UInt64` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L13))
- `public init(_ url: URL, _ time: TimeInterval?,` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L15))
- `public override var hash: Int` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L25))
- `public override func isEqual(_ object: Any?) -> Bool` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L33))
- `public final class Value: NSObject` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L39))
- `public let image: CGImage?` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L40))
- `public let key: Key` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L41))
- `public init(_ image: CGImage?, key: Key)` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L43))
- `public func key(for url: URL, at time: TimeInterval?) -> Key` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L55))
- `public func embeddedPosterDidChange(at url: URL)` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L63))
- `public init(countLimit: Int = 320, totalCostLimit: Int = 120 * 1024 * 1024,` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L77))
- `public func cached(_ key: Key) -> Value?` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L84))
- `public func cacheMissingPoster(for key: Key)` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L91))
- `public func thumbnail(for key: Key) async -> Value` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L97))
- `public func invalidate(_ url: URL, old: TimeInterval?, new: TimeInterval?)` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L136))
- `public func update(_ url: URL, old: TimeInterval?, new: TimeInterval?) async` ([source](../Sources/SBJImaging/Movies/PosterFrameCache.swift#L146))

## [SBJImaging/Presentation/PhotoMenu.swift](../Sources/SBJImaging/Presentation/PhotoMenu.swift)

- `public struct _DefaultPhotoMenuLabel: View` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L21))
- `public var body: some View` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L23))
- `public struct PhotoMenuImportSource: Identifiable` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L66))
- `public let id: String` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L67))
- `public let title: String` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L68))
- `public let systemImage: String` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L69))
- `public let load: @MainActor () async throws -> SBJResourceContent?` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L70))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L72))
- `public struct PhotoMenu<Content: View>: View` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L85))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L149))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L167))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L187))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L205))
- `public var body: some View` ([source](../Sources/SBJImaging/Presentation/PhotoMenu.swift#L588))

## [SBJImaging/Presentation/PhotoMenuOptions.swift](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift)

- `public struct PhotoMenuOptions: OptionSet, Sendable` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L7))
- `public let rawValue: Int` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L8))
- `public static let photos = PhotoMenuOptions(rawValue: 1 << 0)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L11))
- `public static let camera = PhotoMenuOptions(rawValue: 1 << 1)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L12))
- `public static let files = PhotoMenuOptions(rawValue: 1 << 2)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L13))
- `public static let paste = PhotoMenuOptions(rawValue: 1 << 3)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L14))
- `public static let edit = PhotoMenuOptions(rawValue: 1 << 4)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L16))
- `public static let clear = PhotoMenuOptions(rawValue: 1 << 5)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L17))
- `public static let view = PhotoMenuOptions(rawValue: 1 << 6)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L19))
- `public static let share = PhotoMenuOptions(rawValue: 1 << 7)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L20))
- `public static let none: PhotoMenuOptions = []` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L22))
- `public static let imports: PhotoMenuOptions = [.photos, .camera, .files, .paste]` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L24))
- `public static let edits: PhotoMenuOptions = [.edit, .clear]` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L25))
- `public static let reading: PhotoMenuOptions = [.view, .share]` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L26))
- `public static let all: PhotoMenuOptions = [imports, edits, reading]` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L27))
- `public static let modify: PhotoMenuOptions = [imports, edits]` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L28))
- `public init(rawValue: Int)` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L30))
- `public static var canShowPhotos: Bool` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L34))
- `public static var canShowCamera: Bool` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L51))
- `public static var canShowFiles: Bool` ([source](../Sources/SBJImaging/Presentation/PhotoMenuOptions.swift#L59))

## [SBJImaging/Presentation/PhotoThumbnailView.swift](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift)

- `public struct PhotoThumbnailView: View` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L16))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L27))
- `public var body: some View` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L47))
- `public struct PhotoDisplayView: View` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L92))
- `public init(` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L97))
- `public var body: some View` ([source](../Sources/SBJImaging/Presentation/PhotoThumbnailView.swift#L107))

## [SBJImaging/Presentation/PhotoViewer.swift](../Sources/SBJImaging/Presentation/PhotoViewer.swift)

- `public extension SBJBundledContentReference` ([source](../Sources/SBJImaging/Presentation/PhotoViewer.swift#L16))
- `static var imageViewHelp: SBJBundledContentReference` ([source](../Sources/SBJImaging/Presentation/PhotoViewer.swift#L17))
- `public struct PhotoViewer: View` ([source](../Sources/SBJImaging/Presentation/PhotoViewer.swift#L29))
- `public init?(` ([source](../Sources/SBJImaging/Presentation/PhotoViewer.swift#L37))
- `public var body: some View` ([source](../Sources/SBJImaging/Presentation/PhotoViewer.swift#L59))

## [SBJImaging/References/ImageReference.swift](../Sources/SBJImaging/References/ImageReference.swift)

- `public enum ImageReference: Sendable, Hashable` ([source](../Sources/SBJImaging/References/ImageReference.swift#L18))
- `public static func system(_ name: String) -> Self` ([source](../Sources/SBJImaging/References/ImageReference.swift#L24))
- `public static func asset(_ name: String, bundle: Bundle? = nil) -> Self` ([source](../Sources/SBJImaging/References/ImageReference.swift#L26))
- `public static func resource(name: String, extension ext: String? = nil, subdirectory: String? = nil, bundle: Bundle? = nil) -> Self` ([source](../Sources/SBJImaging/References/ImageReference.swift#L30))
- `public static func resource(_ fileName: String, bundle: Bundle? = nil) -> Self` ([source](../Sources/SBJImaging/References/ImageReference.swift#L33))
- `public static func bundled(_ name: String, bundle: Bundle? = nil) -> Self` ([source](../Sources/SBJImaging/References/ImageReference.swift#L44))
- `public var isEmpty: Bool` ([source](../Sources/SBJImaging/References/ImageReference.swift#L46))
- `public extension ImageReference` ([source](../Sources/SBJImaging/References/ImageReference.swift#L56))
- `var image: SBJImage?` ([source](../Sources/SBJImaging/References/ImageReference.swift#L57))
- `public extension ImageReference` ([source](../Sources/SBJImaging/References/ImageReference.swift#L81))
- `var data: Data?` ([source](../Sources/SBJImaging/References/ImageReference.swift#L82))

## [SBJImaging/Rendering/UIImage+.swift](../Sources/SBJImaging/Rendering/UIImage+.swift)

- `public typealias IdentifiableImage = Identified<SBJImage>` ([source](../Sources/SBJImaging/Rendering/UIImage+.swift#L6))

