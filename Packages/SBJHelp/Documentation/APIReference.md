# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJHelp/Configuration/SBJHelpConfiguration.swift](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift)

- `public struct SBJHelpConfiguration` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L10))
- `public var aboutAsset: SBJBundledContentReference?` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L11))
- `public var styleSheetAsset: SBJBundledContentReference?` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L14))
- `public var autoPresentAbout: Bool` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L15))
- `public var applicationSubstitutions: [String: String]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L16))
- `public var substitutions: [String: String]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L17))
- `public var semanticImages: [String: SBJSymbol]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L21))
- `public var nomenclatures: [String: SBJNomenclature]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L23))
- `public var embeddedAssets: [String: SBJBundledContentReference]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L26))
- `public init(` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L28))
- `public mutating func addSymbolSet<S: SBJSymbolSet>(_ type: S.Type)` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L64))
- `public mutating func addNomenclatureSet<N: SBJNomenclatureSet>(_ type: N.Type)` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L69))
- `public static var standardSemanticImages: [String: SBJSymbol]` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L74))
- `public static var standard: Self` ([source](../Sources/SBJHelp/Configuration/SBJHelpConfiguration.swift#L80))

## [SBJHelp/Configuration/SBJHelpSymbology.swift](../Sources/SBJHelp/Configuration/SBJHelpSymbology.swift)

- `public enum SBJHelpSymbology: SBJSymbolSet` ([source](../Sources/SBJHelp/Configuration/SBJHelpSymbology.swift#L4))
- `public static let all: [String: SBJSymbol] = [` ([source](../Sources/SBJHelp/Configuration/SBJHelpSymbology.swift#L5))
- `public enum SBJHelpNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJHelp/Configuration/SBJHelpSymbology.swift#L18))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJHelp/Configuration/SBJHelpSymbology.swift#L19))

## [SBJHelp/Content/SBJHelpSharedStyleSheet.swift](../Sources/SBJHelp/Content/SBJHelpSharedStyleSheet.swift)

- `public enum SBJHelpSharedStyleSheet` ([source](../Sources/SBJHelp/Content/SBJHelpSharedStyleSheet.swift#L5))
- `public static var css: String` ([source](../Sources/SBJHelp/Content/SBJHelpSharedStyleSheet.swift#L6))

## [SBJHelp/Content/SBJHelpTemplateRenderer.swift](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift)

- `public struct SBJHelpTemplateRenderer` ([source](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift#L12))
- `public let configuration: SBJHelpConfiguration` ([source](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift#L13))
- `public init(configuration: SBJHelpConfiguration = .standard)` ([source](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift#L15))
- `public func renderedSource(` ([source](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift#L19))
- `public func standardSubstitutions(for asset: SBJBundledContentReference) -> [String: String]` ([source](../Sources/SBJHelp/Content/SBJHelpTemplateRenderer.swift#L30))

## [SBJHelp/Presentation/SBJHTMLHelpPresenter.swift](../Sources/SBJHelp/Presentation/SBJHTMLHelpPresenter.swift)

- `public struct SBJHTMLHelpPresenter: SBJHelpContentPresenter` ([source](../Sources/SBJHelp/Presentation/SBJHTMLHelpPresenter.swift#L13))
- `public let contentType: UTType = .html` ([source](../Sources/SBJHelp/Presentation/SBJHTMLHelpPresenter.swift#L14))
- `public init()` ([source](../Sources/SBJHelp/Presentation/SBJHTMLHelpPresenter.swift#L16))
- `public func makeView(source: String) -> AnyView` ([source](../Sources/SBJHelp/Presentation/SBJHTMLHelpPresenter.swift#L19))

## [SBJHelp/Presentation/SBJHelpLink.swift](../Sources/SBJHelp/Presentation/SBJHelpLink.swift)

- `public struct SBJHelpLink: View` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L11))
- `public let asset: SBJBundledContentReference` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L12))
- `public let auto: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L13))
- `public let substitutions: [String: String]` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L14))
- `public let configuration: SBJHelpConfiguration` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L15))
- `public let showAbout: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L16))
- `public let presenter: SBJAnyHelpContentPresenter?` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L17))
- `public init(` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L19))
- `public var body: some View` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L35))
- `public struct SBJHelpButton: View` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L79))
- `public let asset: SBJBundledContentReference` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L80))
- `public let auto: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L81))
- `public let substitutions: [String: String]` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L82))
- `public let configuration: SBJHelpConfiguration` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L83))
- `public let showAbout: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L84))
- `public let presenter: SBJAnyHelpContentPresenter?` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L85))
- `public init(` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L87))
- `public var body: some View` ([source](../Sources/SBJHelp/Presentation/SBJHelpLink.swift#L103))

## [SBJHelp/Presentation/SBJHelpPresenter.swift](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift)

- `public protocol SBJHelpContentPresenter` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L10))
- `public struct SBJAnyHelpContentPresenter: SBJHelpContentPresenter` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L16))
- `public let contentType: UTType` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L17))
- `public init<P: SBJHelpContentPresenter>(_ presenter: P)` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L20))
- `public init(` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L25))
- `public func makeView(source: String) -> AnyView` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L33))
- `public enum SBJHelpPresenters` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L39))
- `public static func builtIn(for contentType: UTType) -> SBJAnyHelpContentPresenter?` ([source](../Sources/SBJHelp/Presentation/SBJHelpPresenter.swift#L40))

## [SBJHelp/Presentation/SBJHelpSheet.swift](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift)

- `public struct SBJHelpSheet: View` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L12))
- `public let asset: SBJBundledContentReference` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L15))
- `public let substitutions: [String: String]` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L16))
- `public let configuration: SBJHelpConfiguration` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L17))
- `public let showAbout: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L18))
- `public let presenter: SBJAnyHelpContentPresenter?` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L19))
- `public init(` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L24))
- `public var body: some View` ([source](../Sources/SBJHelp/Presentation/SBJHelpSheet.swift#L72))

## [SBJHelp/Presentation/SBJHelpTrigger.swift](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift)

- `public struct SBJHelpTrigger<Label: View>: View` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L26))
- `public let asset: SBJBundledContentReference` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L27))
- `public let auto: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L28))
- `public let substitutions: [String: String]` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L29))
- `public let configuration: SBJHelpConfiguration` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L30))
- `public let showAbout: Bool` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L31))
- `public let presenter: SBJAnyHelpContentPresenter?` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L32))
- `public init(` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L37))
- `public var body: some View` ([source](../Sources/SBJHelp/Presentation/SBJHelpTrigger.swift#L57))

## [SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift](../Sources/SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift)

- `public struct SBJMarkdownHelpPresenter: SBJHelpContentPresenter` ([source](../Sources/SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift#L9))
- `public let contentType: UTType = UTType(filenameExtension: "md") ?? .plainText` ([source](../Sources/SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift#L10))
- `public init()` ([source](../Sources/SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift#L12))
- `public func makeView(source: String) -> AnyView` ([source](../Sources/SBJHelp/Presentation/SBJMarkdownHelpPresenter.swift#L15))

