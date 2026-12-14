# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJUIVocabulary/Appearance/SBJActiveControlModifier.swift](../Sources/SBJUIVocabulary/Appearance/SBJActiveControlModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJActiveControlModifier.swift#L23))
- `func sbjActiveControl(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJActiveControlModifier.swift#L25))

## [SBJUIVocabulary/Appearance/SBJActiveSearchModifier.swift](../Sources/SBJUIVocabulary/Appearance/SBJActiveSearchModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJActiveSearchModifier.swift#L29))
- `func sbjActiveSearch(_ isActive: Bool = true, padding: CGFloat? = SBJUIAppearance.activeSearchStrokeWidth + 0.5) -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJActiveSearchModifier.swift#L34))

## [SBJUIVocabulary/Appearance/SBJFieldChromeModifier.swift](../Sources/SBJUIVocabulary/Appearance/SBJFieldChromeModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFieldChromeModifier.swift#L76))
- `func invalidDecoration(_ isInvalid: Bool = true) -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFieldChromeModifier.swift#L78))

## [SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift](../Sources/SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift#L34))
- `func sbjFocusedControl() -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift#L36))
- `func sbjFocusedControl(isFocused: FocusState<Bool>.Binding) -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift#L41))
- `func sbjFocusedControl<Value: Hashable>(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJFocusedControlModifier.swift#L46))

## [SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift)

- `public static var selectionColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L4))
- `public static func selectionFillColor(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L6))
- `public static func selectionStrokeColor(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L13))
- `public static func selectionFillOpacity(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L20))
- `public static func selectionFillOpacity(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L30))
- `public static func selectionStrokeOpacity(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L42))
- `public static func selectionStrokeOpacity(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L52))
- `public static func selectionStrokeThickness(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L64))
- `public static func selectionStrokeThickness(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L74))
- `public enum SBJSelectionHighlightEmphasis: Sendable` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L91))
- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L133))
- `func sbjSelectionHighlight(` ([source](../Sources/SBJUIVocabulary/Appearance/SBJSelectionHighlightEmphasis.swift#L136))

## [SBJUIVocabulary/Appearance/SBJUIAppearance.swift](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift)

- `public enum SBJUIAppearance` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L9))
- `public static var invalidColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L12))
- `public static var issueColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L13))
- `public static var changedColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L14))
- `public static var emptyColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L15))
- `public static var activeControlColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L16))
- `public static var activeControlForegroundColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L17))
- `public static var searchActiveColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L18))
- `public static var focusColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L19))
- `public static var inactiveControlColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L20))
- `public static var interactiveColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L21))
- `public static func fieldBorderColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L23))
- `public static func subtleStrokeColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L27))
- `public static func hierarchyCueColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L31))
- `public static func headerFillColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L35))
- `public static func invalidFillColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L39))
- `public static func focusStrokeColor(_ contrast: ColorSchemeContrast) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L43))
- `public static func focusShadowColor(reduceTransparency: Bool) -> Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L47))
- `public static var filteredEmptyFillColor: Color` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L51))
- `public static func secondaryStrokeOpacity(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L57))
- `public static func subtleStrokeOpacity(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L61))
- `public static func hierarchyCueOpacity(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L65))
- `public static func headerFillOpacity(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L69))
- `public static func invalidFillOpacity(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L73))
- `public static func borderThickness(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L77))
- `public static func focusThickness(_ contrast: ColorSchemeContrast) -> Double` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L81))
- `public static let fieldCornerRadius: Double = 6.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L87))
- `public static let activeSearchCornerRadius: Double = fieldCornerRadius` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L88))
- `public static let activeSearchStrokeWidth: Double = 2.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L89))
- `public static let activeSearchDash: [CGFloat] = [6, 3]` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L90))
- `public static let selectionCornerRadius: Double = 8.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L91))
- `public static let transientSelectionCornerRadius: Double = 6.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L92))
- `public static let singleLineFieldMinimumHeight: Double = 24.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L93))
- `public static let compactButtonMinimumSize: Double = 24.0` ([source](../Sources/SBJUIVocabulary/Appearance/SBJUIAppearance.swift#L94))

## [SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift](../Sources/SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift#L4))
- `func sbjInlineNavigationTitle() -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift#L6))
- `public extension View` ([source](../Sources/SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift#L31))
- `func navigationTitle(alerted: Bool = false) -> some View` ([source](../Sources/SBJUIVocabulary/Appearance/View+sbjInlineNavigationTitle.swift#L32))

## [SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift)

- `public struct AttachmentPreviewSheet: View` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift#L16))
- `public let url: URL` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift#L17))
- `public let displayName: String` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift#L18))
- `public init(url: URL, displayName: String)` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift#L20))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentPreviewSheet.swift#L25))

## [SBJUIVocabulary/Attachments/AttachmentsView.swift](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift)

- `public extension SBJBundledContentReference` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L8))
- `static var attachmentsHelp: SBJBundledContentReference` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L9))
- `public struct AttachmentsView<Attachment: Attaching>: View` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L20))
- `public init(` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L47))
- `public init(` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L64))
- `public init<Owner: AttachmentOwner & Observable>(` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L87))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Attachments/AttachmentsView.swift#L108))

## [SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift](../Sources/SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift)

- `public enum SBJAttachmentSymbology: SBJSymbolSet` ([source](../Sources/SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift#L5))
- `public static let all: [String: SBJSymbol] = [` ([source](../Sources/SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift#L6))
- `public enum SBJAttachmentNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift#L17))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJUIVocabulary/Attachments/SBJAttachmentSymbology.swift#L18))

## [SBJUIVocabulary/Buttons/SBJAddButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJAddButton.swift)

- `public struct SBJAddButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJAddButton.swift#L4))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJAddButton.swift#L14))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJAddButton.swift#L26))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJAddButton.swift#L37))

## [SBJUIVocabulary/Buttons/SBJApplyButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJApplyButton.swift)

- `public struct SBJApplyButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJApplyButton.swift#L4))
- `public init(accessibilityLabel: String? = nil, action: @escaping () -> Void)` ([source](../Sources/SBJUIVocabulary/Buttons/SBJApplyButton.swift#L8))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJApplyButton.swift#L13))

## [SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift)

- `public struct SBJCheckboxToggleStyle: ToggleStyle` ([source](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift#L6))
- `public init()` ([source](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift#L7))
- `public func makeBody(configuration: Configuration) -> some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift#L9))
- `public extension ToggleStyle where Self == SBJCheckboxToggleStyle` ([source](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift#L26))
- `static var sbjCheckbox: SBJCheckboxToggleStyle` ([source](../Sources/SBJUIVocabulary/Buttons/SBJCheckboxToggleStyle.swift#L27))

## [SBJUIVocabulary/Buttons/SBJDeleteButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJDeleteButton.swift)

- `public struct SBJDeleteButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDeleteButton.swift#L6))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDeleteButton.swift#L20))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDeleteButton.swift#L36))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDeleteButton.swift#L50))

## [SBJUIVocabulary/Buttons/SBJDisclosureButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJDisclosureButton.swift)

- `public struct SBJDisclosureButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDisclosureButton.swift#L11))
- `public let title: String` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDisclosureButton.swift#L12))
- `public init(_ title: String, isExpanded: Binding<Bool>)` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDisclosureButton.swift#L16))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDisclosureButton.swift#L21))

## [SBJUIVocabulary/Buttons/SBJDismissButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJDismissButton.swift)

- `public struct SBJDismissButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDismissButton.swift#L5))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDismissButton.swift#L11))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJDismissButton.swift#L21))

## [SBJUIVocabulary/Buttons/SBJMoveButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift)

- `public struct SBJMoveButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift#L4))
- `public let direction: SBJMoveDirection` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift#L5))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift#L10))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift#L22))
- `public enum SBJMoveDirection: Sendable` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveButton.swift#L34))

## [SBJUIVocabulary/Buttons/SBJMoveToButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift)

- `public struct SBJMoveToButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift#L4))
- `public let direction: SBJMoveToDirection` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift#L5))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift#L10))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift#L22))
- `public enum SBJMoveToDirection: Sendable` ([source](../Sources/SBJUIVocabulary/Buttons/SBJMoveToButton.swift#L34))

## [SBJUIVocabulary/Buttons/SBJNomenclatureButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJNomenclatureButton.swift)

- `public struct SBJNomenclatureButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJNomenclatureButton.swift#L6))
- `public init(propertyName: String, info: SBJNomenclature?,` ([source](../Sources/SBJUIVocabulary/Buttons/SBJNomenclatureButton.swift#L12))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJNomenclatureButton.swift#L21))

## [SBJUIVocabulary/Buttons/SBJRemoveButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJRemoveButton.swift)

- `public struct SBJRemoveButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJRemoveButton.swift#L6))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJRemoveButton.swift#L11))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJRemoveButton.swift#L21))

## [SBJUIVocabulary/Buttons/SBJSymbolButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift)

- `public struct SBJSymbolButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L10))
- `public let symbol: SBJSymbol` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L11))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L21))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L42))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L69))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJSymbolButton.swift#L83))

## [SBJUIVocabulary/Buttons/SBJToggleButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJToggleButton.swift)

- `public struct SBJToggleButton<Leading: View>: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJToggleButton.swift#L10))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJToggleButton.swift#L18))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJToggleButton.swift#L32))

## [SBJUIVocabulary/Buttons/SBJURLButton.swift](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift)

- `public enum SBJURLButtonStyle: Sendable` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L6))
- `public struct SBJURLButton: View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L18))
- `public let url: URL?` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L19))
- `public let title: String?` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L20))
- `public let style: SBJURLButtonStyle` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L21))
- `public init(` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L24))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/SBJURLButton.swift#L52))

## [SBJUIVocabulary/Buttons/ShowInFinder.swift](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift)

- `public enum SBJFileNavigationNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift#L6))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift#L7))
- `public struct ShowInFinder: View` ([source](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift#L16))
- `public init(url: URL, directory: URL? = nil)` ([source](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift#L20))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Buttons/ShowInFinder.swift#L25))

## [SBJUIVocabulary/Color/CodableColor+UI.swift](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift)

- `public init(color: Color.Resolved)` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L12))
- `public var swiftUIColor: Color` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L21))
- `public extension CodableColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L32))
- `init(color: UIColor)` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L33))
- `var red: CGFloat = 0` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L34))
- `var green: CGFloat = 0` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L35))
- `var blue: CGFloat = 0` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L36))
- `var alpha: CGFloat = 0` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L37))
- `var uiColor: UIColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L45))
- `public extension CodableColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L57))
- `init(color: NSColor)` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L58))
- `var nsColor: NSColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L66))
- `public extension CodableColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L73))
- `var sbjColor: SBJColor` ([source](../Sources/SBJUIVocabulary/Color/CodableColor+UI.swift#L74))

## [SBJUIVocabulary/Color/ColorPickerView.swift](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift)

- `public struct ColorPickerView: UIViewControllerRepresentable` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L11))
- `public init(title: String, selectedColor: Binding<Color>)` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L15))
- `public class Coordinator: NSObject, UIColorPickerViewControllerDelegate` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L20))
- `public func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController)` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L27))
- `public func colorPickerViewController(_ viewController: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool)` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L29))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L34))
- `public func makeUIViewController(context: Context) -> UIColorPickerViewController` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L38))
- `public func updateUIViewController(_ uiViewController: UIColorPickerViewController, context: Context)` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L51))
- `public struct ColorPickerView: View` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L61))
- `public init(title: String, selectedColor: Binding<Color>)` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L66))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Color/ColorPickerView.swift#L71))

## [SBJUIVocabulary/Color/ColorVariants.swift](../Sources/SBJUIVocabulary/Color/ColorVariants.swift)

- `public enum ColorVariants` ([source](../Sources/SBJUIVocabulary/Color/ColorVariants.swift#L17))
- `public extension CodableColor` ([source](../Sources/SBJUIVocabulary/Color/ColorVariants.swift#L28))
- `init(color: ColorVariants)` ([source](../Sources/SBJUIVocabulary/Color/ColorVariants.swift#L29))
- `init(color: Color)` ([source](../Sources/SBJUIVocabulary/Color/ColorVariants.swift#L47))

## [SBJUIVocabulary/Color/UIColor+.swift](../Sources/SBJUIVocabulary/Color/UIColor+.swift)

- `public typealias SBJColor = UIColor` ([source](../Sources/SBJUIVocabulary/Color/UIColor+.swift#L3))
- `public typealias SBJColor = NSColor` ([source](../Sources/SBJUIVocabulary/Color/UIColor+.swift#L6))
- `public extension SBJColor` ([source](../Sources/SBJUIVocabulary/Color/UIColor+.swift#L9))
- `var brightness: CGFloat` ([source](../Sources/SBJUIVocabulary/Color/UIColor+.swift#L10))
- `var isLight: Bool` ([source](../Sources/SBJUIVocabulary/Color/UIColor+.swift#L21))

## [SBJUIVocabulary/Fields/NumberTextField.swift](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift)

- `public struct NumberTextField: View` ([source](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift#L14))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift#L30))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift#L42))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift#L52))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/NumberTextField.swift#L64))

## [SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift)

- `public struct PlaceholderMultilineTextField<Placeholder: View>: View` ([source](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift#L13))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift#L32))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift#L53))
- `public init<Accessories: View>(` ([source](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift#L76))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/PlaceholderMultilineTextField.swift#L103))

## [SBJUIVocabulary/Fields/SBJAnyBinding.swift](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift)

- `public struct SBJAnyBinding` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L10))
- `public let valueType: Any.Type` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L11))
- `public init<Value>(_ binding: Binding<Value>)` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L17))
- `public func binding<Value>(as type: Value.Type = Value.self) -> Binding<Value>` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L31))
- `public extension Binding` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L56))
- `func sbjBinding<Other>(as type: Other.Type = Other.self) -> Binding<Other>` ([source](../Sources/SBJUIVocabulary/Fields/SBJAnyBinding.swift#L61))

## [SBJUIVocabulary/Fields/SBJMultilineFieldModifier.swift](../Sources/SBJUIVocabulary/Fields/SBJMultilineFieldModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Fields/SBJMultilineFieldModifier.swift#L20))
- `func sbjMultilineField(` ([source](../Sources/SBJUIVocabulary/Fields/SBJMultilineFieldModifier.swift#L18))

## [SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift](../Sources/SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift#L61))
- `func sbjSingleLineField() -> some View` ([source](../Sources/SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift#L62))
- `func sbjSingleLineField(isFocused: FocusState<Bool>.Binding) -> some View` ([source](../Sources/SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift#L66))
- `func oneLiner<Value: Hashable>(` ([source](../Sources/SBJUIVocabulary/Fields/SBJOneLineFieldModifier.swift#L70))

## [SBJUIVocabulary/Fields/SBJParsedTextDraft.swift](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift)

- `public struct SBJParsedTextDraft` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L3))
- `public private(set) var text = ""` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L4))
- `public private(set) var isValid = true` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L5))
- `public init()` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L7))
- `public mutating func edit<Value>(_ newText: String, parse: (String) -> Value?) -> Value?` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L9))
- `public mutating func reset(to formattedValue: String)` ([source](../Sources/SBJUIVocabulary/Fields/SBJParsedTextDraft.swift#L16))

## [SBJUIVocabulary/Fields/SBJPrecisionSlider.swift](../Sources/SBJUIVocabulary/Fields/SBJPrecisionSlider.swift)

- `public struct SBJPrecisionSlider: View` ([source](../Sources/SBJUIVocabulary/Fields/SBJPrecisionSlider.swift#L6))
- `@Binding public var value: Double` ([source](../Sources/SBJUIVocabulary/Fields/SBJPrecisionSlider.swift#L7))
- `public init(value: Binding<Double>, range: ClosedRange<Double>, ticks: Int = 20)` ([source](../Sources/SBJUIVocabulary/Fields/SBJPrecisionSlider.swift#L11))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/SBJPrecisionSlider.swift#L23))

## [SBJUIVocabulary/Fields/SBJSliderNomenclature.swift](../Sources/SBJUIVocabulary/Fields/SBJSliderNomenclature.swift)

- `public enum SBJSliderNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJUIVocabulary/Fields/SBJSliderNomenclature.swift#L5))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJUIVocabulary/Fields/SBJSliderNomenclature.swift#L6))

## [SBJUIVocabulary/Fields/SBJTextInputPolicy.swift](../Sources/SBJUIVocabulary/Fields/SBJTextInputPolicy.swift)

- `public func sbjTextInput(_ presentation: SBJStringPresentationValue) -> some View` ([source](../Sources/SBJUIVocabulary/Fields/SBJTextInputPolicy.swift#L10))

## [SBJUIVocabulary/Fields/SBJVolumeSlider.swift](../Sources/SBJUIVocabulary/Fields/SBJVolumeSlider.swift)

- `public struct SBJVolumeSlider: View` ([source](../Sources/SBJUIVocabulary/Fields/SBJVolumeSlider.swift#L7))
- `public init(value: Binding<Double>)` ([source](../Sources/SBJUIVocabulary/Fields/SBJVolumeSlider.swift#L11))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/SBJVolumeSlider.swift#L15))

## [SBJUIVocabulary/Fields/SearchField.swift](../Sources/SBJUIVocabulary/Fields/SearchField.swift)

- `public struct SearchField<S: SearchProtocol>: View` ([source](../Sources/SBJUIVocabulary/Fields/SearchField.swift#L6))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/SearchField.swift#L12))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/SearchField.swift#L24))

## [SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift)

- `public struct SBJFieldSizing: Sendable, Equatable` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift#L13))
- `public let minimum: CGFloat` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift#L14))
- `public let ideal: CGFloat` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift#L15))
- `public let maximum: CGFloat` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift#L16))
- `public init(minimum: CGFloat, ideal: CGFloat, maximum: CGFloat)` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJFieldSizing.swift#L18))

## [SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift)

- `public enum SBJNumericFieldSizing` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift#L16))
- `public static let unboundedInteger = SBJFieldSizing(minimum: 88, ideal: 120, maximum: 168)` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift#L17))
- `public static let unboundedNumber = SBJFieldSizing(minimum: 96, ideal: 140, maximum: 196)` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift#L18))
- `public static func integer(range: ClosedRange<Int>?, locale: Locale) -> SBJFieldSizing` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift#L20))
- `public static func number(range: ClosedRange<Double>?, locale: Locale) -> SBJFieldSizing` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJNumericFieldSizing.swift#L34))

## [SBJUIVocabulary/Fields/Sizing/SBJPreferredFieldWidthModifier.swift](../Sources/SBJUIVocabulary/Fields/Sizing/SBJPreferredFieldWidthModifier.swift)

- `public func sbjPreferredFieldWidth(_ sizing: SBJFieldSizing) -> some View` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJPreferredFieldWidthModifier.swift#L31))

## [SBJUIVocabulary/Fields/Sizing/SBJTextFieldSizing.swift](../Sources/SBJUIVocabulary/Fields/Sizing/SBJTextFieldSizing.swift)

- `public enum SBJTextFieldSizing` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJTextFieldSizing.swift#L12))
- `public static func singleLine(maximumLength: Int?) -> SBJFieldSizing?` ([source](../Sources/SBJUIVocabulary/Fields/Sizing/SBJTextFieldSizing.swift#L16))

## [SBJUIVocabulary/Fields/UnitValueControl.swift](../Sources/SBJUIVocabulary/Fields/UnitValueControl.swift)

- `public struct UnitValueControl<Unit: UnitType>: View` ([source](../Sources/SBJUIVocabulary/Fields/UnitValueControl.swift#L10))
- `public init(` ([source](../Sources/SBJUIVocabulary/Fields/UnitValueControl.swift#L18))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Fields/UnitValueControl.swift#L32))

## [SBJUIVocabulary/Font/CodableFont+UI.swift](../Sources/SBJUIVocabulary/Font/CodableFont+UI.swift)

- `public var font: SBJFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFont+UI.swift#L15))
- `public func font(scale: Double) -> SBJFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFont+UI.swift#L21))
- `public extension CodableFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFont+UI.swift#L43))
- `static func sbjEditorFieldIsVisuallyIneffective<Value>(` ([source](../Sources/SBJUIVocabulary/Font/CodableFont+UI.swift#L45))

## [SBJUIVocabulary/Font/CodableFontCache.swift](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift)

- `public typealias SBJFontDescriptor = UIFontDescriptor` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L10))
- `public extension CodableFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L13))
- `func nativeFont(scale: Double = 1) -> SBJFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L15))
- `public extension CodableFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L21))
- `func uiFont(scale: Double = 1) -> UIFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L22))
- `public typealias SBJFontDescriptor = NSFontDescriptor` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L25))
- `public extension CodableFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L26))
- `func nsFont(scale: Double = 1) -> NSFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L27))
- `public final class CodableFontCache: @unchecked Sendable` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L41))
- `public struct FamilyCapabilities: Sendable` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L42))
- `public let weightIsEffective: Bool` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L44))
- `public let italicIsEffective: Bool` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L46))
- `public let widthIsEffective: Bool` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L48))
- `public static let shared: CodableFontCache =` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L51))
- `public init()` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L80))
- `public func preflightInBackground()` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L85))
- `public func preflight()` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L93))
- `public var availableFontFamilies: [String]` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L99))
- `public func capabilities(forFamily name: FontFamily?) -> FamilyCapabilities` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L108))
- `public func font(for font: CodableFont, scale: Double = 1.0) -> SBJFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L189))
- `public func uncachedFont(for font: CodableFont, scale: Double = 1.0) -> SBJFont` ([source](../Sources/SBJUIVocabulary/Font/CodableFontCache.swift#L209))

## [SBJUIVocabulary/Font/SBJFont.swift](../Sources/SBJUIVocabulary/Font/SBJFont.swift)

- `public typealias SBJFont = UIFont` ([source](../Sources/SBJUIVocabulary/Font/SBJFont.swift#L3))
- `public typealias SBJFont = NSFont` ([source](../Sources/SBJUIVocabulary/Font/SBJFont.swift#L6))

## [SBJUIVocabulary/Menus/SBJSelectionMenu.swift](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift)

- `public enum SBJSelectionNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L3))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L4))
- `public struct SBJSelectionMenu<Content: View>: View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L9))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L15))
- `public init<MenuLabel: View>(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L26))
- `public init<CollapsedContent: View, MenuLabel: View>(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L39))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L50))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L59))
- `public struct SBJMenuChoice: Identifiable, Equatable` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L116))
- `public let id: Int` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L117))
- `public let title: String` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L118))
- `public let isEnabled: Bool` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L119))
- `public init(id: Int, title: String, isEnabled: Bool = true)` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L121))
- `public extension SBJSelectionMenu where Content == EmptyView` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L196))
- `init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenu.swift#L199))

## [SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift)

- `public struct SBJSelectionMenuLabel: View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift#L8))
- `public let text: String` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift#L9))
- `public let options: [String]` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift#L10))
- `public init(text: String, options: [String] = [])` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift#L12))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionMenuLabel.swift#L17))

## [SBJUIVocabulary/Menus/SBJSelectionView.swift](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift)

- `public struct SBJSelectionView<Element: Identifiable, Label: View>: View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L7))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L22))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L42))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L64))
- `public init(` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L87))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Menus/SBJSelectionView.swift#L108))

## [SBJUIVocabulary/Sharing/Activities/SBJShareActivity.swift](../Sources/SBJUIVocabulary/Sharing/Activities/SBJShareActivity.swift)

- `public typealias SBJShareActivity = UIActivity` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJShareActivity.swift#L3))
- `public typealias SBJShareActivity = NSSharingService` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJShareActivity.swift#L6))

## [SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift)

- `public struct SBJSharePayload` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L13))
- `public let activityItems: [Any]` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L14))
- `public let applicationActivities: [SBJShareActivity]?` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L15))
- `public init(activityItems: [Any], applicationActivities: [SBJShareActivity]? = nil)` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L17))
- `public init(_ activityItem: Any, applicationActivities: [SBJShareActivity]? = nil)` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L22))
- `public init(_ image: SBJImage, title: String? = nil, applicationActivities: [SBJShareActivity]? = nil)` ([source](../Sources/SBJUIVocabulary/Sharing/Activities/SBJSharePayload.swift#L26))

## [SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift)

- `public struct DocumentDestinationPicker: UIViewControllerRepresentable` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L9))
- `public init(onSelect: @escaping (URL) -> Void, onCancel: @escaping () -> Void)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L13))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L18))
- `public func makeUIViewController(context: Context) -> UIDocumentPickerViewController` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L22))
- `public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L30))
- `public final class Coordinator: NSObject, UIDocumentPickerDelegate` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L32))
- `public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL])` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L41))
- `public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L49))
- `public struct DocumentDestinationPicker: NSViewRepresentable` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L58))
- `public init(onSelect: @escaping (URL) -> Void, onCancel: @escaping () -> Void)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L62))
- `public func makeNSView(context: Context) -> NSView` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L67))
- `public func updateNSView(_ nsView: NSView, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentDestinationPicker.swift#L85))

## [SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift)

- `public struct DocumentExportView: UIViewControllerRepresentable` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L6))
- `public init(urls: [URL], asCopy: Bool = true)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L10))
- `public func makeUIViewController(context: Context) -> UIDocumentPickerViewController` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L15))
- `public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L19))
- `public struct DocumentExportView: NSViewRepresentable` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L26))
- `public init(urls: [URL], asCopy: Bool = true)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L30))
- `public func makeNSView(context: Context) -> NSView` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L35))
- `public func updateNSView(_ nsView: NSView, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentExportView.swift#L73))

## [SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift)

- `public struct DocumentPreviewSheet: View` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift#L6))
- `public let url: URL` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift#L9))
- `public let displayName: String` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift#L10))
- `public init(url: URL, displayName: String)` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift#L12))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Sharing/Documents/DocumentPreviewSheet.swift#L17))

## [SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift)

- `public struct ComposedMessage: Sendable` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L8))
- `public struct Attachment: Sendable` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L9))
- `public let content: SBJResourceContent` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L10))
- `public let filename: String` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L11))
- `public init(content: SBJResourceContent, filename: String)` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L13))
- `public let recipients: [String]` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L22))
- `public let body: String` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L23))
- `public let attachments: [Attachment]` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L24))
- `public init(recipients: [String], body: String, attachments: [Attachment])` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L26))
- `public init(recipients: String, body: String, attachments: [Attachment])` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L32))
- `public enum MessageComposeError: LocalizedError, Sendable` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L48))
- `public var errorDescription: String?` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L54))
- `public struct MessageComposeView: UIViewControllerRepresentable` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L68))
- `public let message: ComposedMessage` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L69))
- `public let onFinish: (MessageComposeResult) -> Void` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L70))
- `public init(message: ComposedMessage, onFinish: @escaping (MessageComposeResult) -> Void)` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L72))
- `public static var canSendAttachments: Bool` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L77))
- `public static var canSendText: Bool` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L81))
- `public static func validationError(for message: ComposedMessage) -> MessageComposeError?` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L85))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L97))
- `public func makeUIViewController(context: Context) -> MFMessageComposeViewController` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L101))
- `public func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L123))
- `public static func dismantleUIViewController(_ uiViewController: MFMessageComposeViewController, coordinator: Coordinator)` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L125))
- `public final class Coordinator: NSObject, @preconcurrency MFMessageComposeViewControllerDelegate` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L130))
- `public func messageComposeViewController(` ([source](../Sources/SBJUIVocabulary/Sharing/Messaging/MessageComposeView.swift#L138))

## [SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift)

- `public struct PresentationChromeSuppressionAction: Sendable` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L8))
- `public init(` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L12))
- `public func begin()` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L21))
- `public func end()` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L26))
- `public extension EnvironmentValues` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L35))
- `var presentationChromeSuppression: PresentationChromeSuppressionAction` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/PresentationChromeSuppression.swift#L36))

## [SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift)

- `public struct SBJShareButton<Label: View>: View` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift#L9))
- `public init(` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift#L18))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift#L36))
- `public extension SBJShareButton where Label == SwiftUI.Label<Text, Image>` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift#L52))
- `init(` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJShareButton.swift#L53))

## [SBJUIVocabulary/Sharing/Presentation/SBJSharePresentationHost.swift](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresentationHost.swift)

- `public struct SBJSharePresentationHost<Content: View>: View` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresentationHost.swift#L13))
- `public init(` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresentationHost.swift#L21))
- `public var body: some View` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresentationHost.swift#L27))

## [SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift)

- `public final class SBJSharePresenter` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift#L19))
- `public init()` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift#L22))
- `public var isPresenting: Bool` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift#L24))
- `public func present(` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/SBJSharePresenter.swift#L32))

## [SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift)

- `public struct ShareSheet` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L6))
- `public init(activityItems: [Any], applicationActivities: [SBJShareActivity]? = nil, dismissed: (() -> Void)? = nil)` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L11))
- `public func makeUIViewController(context: Context) -> UIActivityViewController` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L21))
- `public func updateUIViewController(_ controller: UIActivityViewController, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L30))
- `public func makeCoordinator() -> Coordinator` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L35))
- `public func makeNSView(context: Context) -> NSView` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L37))
- `public func updateNSView(_ view: NSView, context: Context)` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L48))
- `public final class Coordinator: NSObject, NSSharingServicePickerDelegate` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L50))
- `public func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, sharingServicesForItems items: [Any], proposedSharingServices proposed: [NSSharingService]) -> [NSSharingService]` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L60))
- `public func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?)` ([source](../Sources/SBJUIVocabulary/Sharing/Presentation/ShareSheet.swift#L64))

## [SBJUIVocabulary/ViewModifiers/View+applyIf.swift](../Sources/SBJUIVocabulary/ViewModifiers/View+applyIf.swift)

- `public extension View` ([source](../Sources/SBJUIVocabulary/ViewModifiers/View+applyIf.swift#L3))
- `func applyIf<T>(_ value: T?, transform: (Self, T) -> some View) -> some View` ([source](../Sources/SBJUIVocabulary/ViewModifiers/View+applyIf.swift#L5))

