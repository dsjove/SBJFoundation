# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJLocalization/Application/AppInfo.swift](../Sources/SBJLocalization/Application/AppInfo.swift)

- `public enum AppInfo` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L3))
- `public static let companyName: String = "Software by Jove"` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L5))
- `public static let supportEmail: String = "softwarebyjove@gmail.com"` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L6))
- `public static let supportURL: String = "https://github.com/dsjove/SoftwareByJove"` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L7))
- `public static var privacyPolicyURL: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L8))
- `public static var displayName: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L10))
- `public static var version: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L14))
- `public static var build: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L18))
- `public static var fullVersion: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L22))
- `public static var bundleIdentifier: String` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L26))
- `public static var icon: SBJImage?` ([source](../Sources/SBJLocalization/Application/AppInfo.swift#L30))

## [SBJLocalization/Application/Bundle+Metadata.swift](../Sources/SBJLocalization/Application/Bundle+Metadata.swift)

- `public extension Bundle` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L8))
- `var displayName: String?` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L9))
- `var version: String?` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L14))
- `var build: String?` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L18))
- `var fullVersion: String?` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L22))
- `var icon: SBJImage?` ([source](../Sources/SBJLocalization/Application/Bundle+Metadata.swift#L37))

## [SBJLocalization/Application/Error+.swift](../Sources/SBJLocalization/Application/Error+.swift)

- `public extension Error` ([source](../Sources/SBJLocalization/Application/Error+.swift#L3))
- `func printAsNSError()` ([source](../Sources/SBJLocalization/Application/Error+.swift#L4))
- `let nsError = self as NSError` ([source](../Sources/SBJLocalization/Application/Error+.swift#L5))
- `var detailedDescription: String` ([source](../Sources/SBJLocalization/Application/Error+.swift#L16))
- `public extension DecodingError` ([source](../Sources/SBJLocalization/Application/Error+.swift#L24))
- `var fullDescription: String` ([source](../Sources/SBJLocalization/Application/Error+.swift#L25))
- `let context: Context` ([source](../Sources/SBJLocalization/Application/Error+.swift#L26))
- `let reason: String` ([source](../Sources/SBJLocalization/Application/Error+.swift#L27))
- `let path = context.codingPath` ([source](../Sources/SBJLocalization/Application/Error+.swift#L50))

## [SBJLocalization/Application/Identified.swift](../Sources/SBJLocalization/Application/Identified.swift)

- `public struct Identified<T>: Identifiable, Hashable` ([source](../Sources/SBJLocalization/Application/Identified.swift#L3))
- `public let id: UUID` ([source](../Sources/SBJLocalization/Application/Identified.swift#L4))
- `public let value: T` ([source](../Sources/SBJLocalization/Application/Identified.swift#L5))
- `public init(_ value: T, id: UUID = UUID())` ([source](../Sources/SBJLocalization/Application/Identified.swift#L7))
- `public static func == (lhs: Self, rhs: Self) -> Bool` ([source](../Sources/SBJLocalization/Application/Identified.swift#L12))
- `public func hash(into hasher: inout Hasher)` ([source](../Sources/SBJLocalization/Application/Identified.swift#L16))

## [SBJLocalization/Application/Jargon.swift](../Sources/SBJLocalization/Application/Jargon.swift)

- `public struct JargonFormatter: Sendable` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L5))
- `public init<Value: Sendable>(` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L8))
- `public func format<Value: Sendable>(_ value: Value) -> String?` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L18))
- `public struct Jargon: Sendable, Identifiable` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L23))
- `public let id: String` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L24))
- `public init(` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L28))
- `public func word(_ key: String) -> String?` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L39))
- `public func text(_ key: String?) -> String?` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L43))
- `public func formatter(_ key: String) -> JargonFormatter?` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L48))
- `public func format<Value: Sendable>(_ key: String?, value: Value) -> String?` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L52))
- `public static let standard = Jargon("Standard")` ([source](../Sources/SBJLocalization/Application/Jargon.swift#L57))

## [SBJLocalization/Application/MacFlavor.swift](../Sources/SBJLocalization/Application/MacFlavor.swift)

- `public enum MacFlavor` ([source](../Sources/SBJLocalization/Application/MacFlavor.swift#L5))
- `public init?()` ([source](../Sources/SBJLocalization/Application/MacFlavor.swift#L10))
- `public extension ProcessInfo` ([source](../Sources/SBJLocalization/Application/MacFlavor.swift#L28))
- `static var isAnyMac: Bool` ([source](../Sources/SBJLocalization/Application/MacFlavor.swift#L29))

## [SBJLocalization/Application/ObserveValue.swift](../Sources/SBJLocalization/Application/ObserveValue.swift)

- `public final class ObserveToken: @unchecked Sendable` ([source](../Sources/SBJLocalization/Application/ObserveValue.swift#L11))
- `public init()` ([source](../Sources/SBJLocalization/Application/ObserveValue.swift#L15))
- `public func cancel()` ([source](../Sources/SBJLocalization/Application/ObserveValue.swift#L17))
- `public func observeValue<S: AnyObject, V>(` ([source](../Sources/SBJLocalization/Application/ObserveValue.swift#L87))
- `public func observeValue<S: AnyObject, C: AnyObject, V>(` ([source](../Sources/SBJLocalization/Application/ObserveValue.swift#L110))

## [SBJLocalization/Application/PendingAlert.swift](../Sources/SBJLocalization/Application/PendingAlert.swift)

- `public struct PendingAlert: Identifiable` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L3))
- `public let id: UUID` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L4))
- `public let alertable: any Alertable` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L5))
- `public let action: () -> Void` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L6))
- `public let dismissAction: () -> Void` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L7))
- `public init(` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L9))
- `public protocol Alertable` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L22))
- `public extension View` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L30))
- `func pendingAlert(_ pendingAlert: Binding<PendingAlert?>) -> some View` ([source](../Sources/SBJLocalization/Application/PendingAlert.swift#L45))

## [SBJLocalization/Application/SBJImage+Presentation.swift](../Sources/SBJLocalization/Application/SBJImage+Presentation.swift)

- `public extension SBJImage` ([source](../Sources/SBJLocalization/Application/SBJImage+Presentation.swift#L12))
- `var sbjCGImage: CGImage?` ([source](../Sources/SBJLocalization/Application/SBJImage+Presentation.swift#L13))
- `var sbjSwiftUIImage: Image` ([source](../Sources/SBJLocalization/Application/SBJImage+Presentation.swift#L21))

## [SBJLocalization/Application/SBJImage.swift](../Sources/SBJLocalization/Application/SBJImage.swift)

- `public typealias SBJImage = UIImage` ([source](../Sources/SBJLocalization/Application/SBJImage.swift#L5))
- `public typealias SBJImage = NSImage` ([source](../Sources/SBJLocalization/Application/SBJImage.swift#L8))

## [SBJLocalization/Application/UIImage+OptionalData.swift](../Sources/SBJLocalization/Application/UIImage+OptionalData.swift)

- `public extension UIImage` ([source](../Sources/SBJLocalization/Application/UIImage+OptionalData.swift#L4))

## [SBJLocalization/Application/UIImage+resize.swift](../Sources/SBJLocalization/Application/UIImage+resize.swift)

- `public extension SBJImage` ([source](../Sources/SBJLocalization/Application/UIImage+resize.swift#L8))
- `func resized(toFit size: CGSize) -> SBJImage` ([source](../Sources/SBJLocalization/Application/UIImage+resize.swift#L9))
- `let scale = min(` ([source](../Sources/SBJLocalization/Application/UIImage+resize.swift#L16))
- `let targetSize = CGSize(` ([source](../Sources/SBJLocalization/Application/UIImage+resize.swift#L26))

## [SBJLocalization/Invariant/HasContentCheckable.swift](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift)

- `public protocol HasContentCheckable` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L7))
- `public extension HasContentCheckable` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L12))
- `func invariant(at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L13))
- `func invariant<Root>(at keyPath: KeyPath<Root, Self>) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L15))
- `func debugInvariant(at keyPath: SBJValidationKeyPath = .root) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L22))
- `func debugInvariant<Root>(at keyPath: KeyPath<Root, Self>) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L30))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L38))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L42))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L46))
- `public func invariant(at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L54))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L62))
- `public func invariant(at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L67))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L77))
- `public func invariant(at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L82))
- `public var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L92))
- `public func invariant(at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L96))
- `public extension Sequence` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L105))
- `var hasContent: Bool` ([source](../Sources/SBJLocalization/Invariant/HasContentCheckable.swift#L106))

## [SBJLocalization/Invariant/SBJInvariantCheck.swift](../Sources/SBJLocalization/Invariant/SBJInvariantCheck.swift)

- `public enum SBJInvariantCheck` ([source](../Sources/SBJLocalization/Invariant/SBJInvariantCheck.swift#L4))
- `public static func validate<T>(_ value: T, at keyPath: SBJValidationKeyPath) throws` ([source](../Sources/SBJLocalization/Invariant/SBJInvariantCheck.swift#L5))
- `public static func validationError<T>(_ value: T, at keyPath: SBJValidationKeyPath) -> SBJValidationError?` ([source](../Sources/SBJLocalization/Invariant/SBJInvariantCheck.swift#L11))
- `public static func require(` ([source](../Sources/SBJLocalization/Invariant/SBJInvariantCheck.swift#L22))

## [SBJLocalization/Invariant/SBJStructuralComparable.swift](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift)

- `public protocol SBJStructuralComparable` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L7))
- `public extension SBJStructuralComparable` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L12))
- `func _sbjStructuralEqualsAny(_ other: Any) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L13))
- `public protocol SBJStructuralScalar: SBJStructuralComparable, Equatable` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L22))
- `public extension SBJStructuralScalar` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L24))
- `func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L25))
- `public enum SBJStructuralCompare` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L31))
- `public static func equals<Value>(_ lhs: Value, _ rhs: Value) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L32))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L55))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L60))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L67))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L70))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L74))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L78))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L83))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L88))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L94))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L103))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L109))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L119))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L127))
- `public func sbjStructuralEquals(_ other: Self) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJStructuralComparable.swift#L145))

## [SBJLocalization/Invariant/SBJValidationError.swift](../Sources/SBJLocalization/Invariant/SBJValidationError.swift)

- `public struct SBJValidationError: LocalizedError, @unchecked Sendable` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L8))
- `public let keyPath: SBJValidationKeyPath` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L9))
- `public let message: String` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L10))
- `public let valueDescription: String?` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L11))
- `public init(_ message: String, at keyPath: SBJValidationKeyPath)` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L13))
- `public init<Value>(_ value: Value, at keyPath: SBJValidationKeyPath, _ message: String)` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L19))
- `public init<Root, Value>(_ message: String, at keyPath: KeyPath<Root, Value>)` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L25))
- `public init<Root, Value>(_ value: Value, at keyPath: KeyPath<Root, Value>, _ message: String)` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L29))
- `public var errorDescription: String?` ([source](../Sources/SBJLocalization/Invariant/SBJValidationError.swift#L33))

## [SBJLocalization/Invariant/SBJValidationKeyPath.swift](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift)

- `public struct SBJValidationKeyPath: @unchecked Sendable, CustomStringConvertible, CustomDebugStringConvertible` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L9))
- `public init<Root, Value>(_ keyPath: KeyPath<Root, Value>)` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L19))
- `public static var root: Self` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L28))
- `public func appending<Root, Value>(_ keyPath: KeyPath<Root, Value>) -> Self` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L30))
- `public func appending(index: Int, title: String? = nil) -> Self` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L34))
- `public func appending<Key>(key: Key) -> Self` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L40))
- `public func appending<Element>(element: Element, title: String? = nil) -> Self` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L46))
- `public func contains(property keyPath: AnyKeyPath) -> Bool` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L50))
- `public var description: String` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L61))
- `public var debugDescription: String` ([source](../Sources/SBJLocalization/Invariant/SBJValidationKeyPath.swift#L79))

## [SBJLocalization/Nomenclature/Accessible+UI.swift](../Sources/SBJLocalization/Nomenclature/Accessible+UI.swift)

- `public extension View` ([source](../Sources/SBJLocalization/Nomenclature/Accessible+UI.swift#L46))
- `func accessibility(_ item: AccessibleItem?) -> some View` ([source](../Sources/SBJLocalization/Nomenclature/Accessible+UI.swift#L47))
- `func accessibility(_ info: SBJNomenclature) -> some View` ([source](../Sources/SBJLocalization/Nomenclature/Accessible+UI.swift#L52))
- `func accessibility(` ([source](../Sources/SBJLocalization/Nomenclature/Accessible+UI.swift#L56))

## [SBJLocalization/Nomenclature/AccessibleItem.swift](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift)

- `public struct AccessibleItem: Sendable, Equatable, Hashable` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L4))
- `public let accessibilityLabel: String?` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L5))
- `public let accessibilityHint: String?` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L6))
- `public let accessibilityValue: String?` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L7))
- `public init(` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L9))
- `public var isEmpty: Bool` ([source](../Sources/SBJLocalization/Nomenclature/AccessibleItem.swift#L19))

## [SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift)

- `public extension SBJNomenclature` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L4))
- `static let titleNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L5))
- `static let summaryNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L8))
- `static let detailsNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L11))
- `static let aliasesNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L14))
- `static let symbolNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L17))
- `static let accessibilityLabelNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L20))
- `static let accessibilityHintNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L23))
- `static let childrenNomenclature = SBJNomenclature(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature+Nomenclature.swift#L26))


## [SBJLocalization/Nomenclature/SBJNomenclature.swift](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift)

- `public struct SBJNomenclature: Sendable, Equatable` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L5))
- `public let title: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L6))
- `public let summary: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L7))
- `public let details: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L9))
- `public let aliases: [String]` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L12))
- `public let symbol: SBJSymbol?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L13))
- `public let accessibilityLabel: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L14))
- `public let accessibilityHint: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L15))
- `public init(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L19))
- `public var nonEmptyTitle: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L40))
- `public var accessibility: AccessibleItem` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L44))
- `public let children: [String: SBJNomenclature]` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclature.swift#L17))


## [SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift)

- `public protocol SBJNomenclatureProviding` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L5))
- `public static var nomenclature: SBJNomenclature` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L10))
- `public extension SBJNomenclature` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L13))
- `func mergingDefaults(from defaults: SBJNomenclature) -> SBJNomenclature` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L16))
- `public enum SBJNomenclatureResolver` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L34))
- `public static func resolve<Value>(` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureProviding.swift#L35))

## [SBJLocalization/Nomenclature/SBJNomenclatureSet.swift](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureSet.swift)

- `public protocol SBJNomenclatureSet` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureSet.swift#L6))
- `public extension SBJNomenclatureSet` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureSet.swift#L10))
- `static subscript(dynamicMember name: String) -> SBJNomenclature` ([source](../Sources/SBJLocalization/Nomenclature/SBJNomenclatureSet.swift#L14))

## [SBJLocalization/Nomenclature/SBJTextPresentable.swift](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift)

- `public protocol SBJTextPresentable` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L5))
- `public extension SBJTextPresentable` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L12))
- `var accessibilityValue: String?` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L13))
- `var abbreviation: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L15))
- `var multiLineDescription: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L19))
- `public extension SBJTextPresentable where Self: RawRepresentable, Self.RawValue == String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L24))
- `nonisolated var presentedValue: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L25))
- `public extension Sequence where Element == String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L28))
- `var presentationList: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L30))
- `var presentationNotes: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L35))
- `public extension Sequence where Element: SBJTextPresentable` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L40))
- `var presentationList: String` ([source](../Sources/SBJLocalization/Nomenclature/SBJTextPresentable.swift#L42))

## [SBJLocalization/Search/SearchProtocol.swift](../Sources/SBJLocalization/Search/SearchProtocol.swift)

- `public protocol SearchProtocol` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L5))
- `public extension SearchProtocol` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L10))
- `var isEmpty: Bool` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L11))
- `public var text: String` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L15))
- `public protocol Predicated` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L22))
- `public var trimmed: String` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L27))
- `public var normalizedSearchText:  String` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L31))
- `public var querify: String?` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L36))
- `public func predicated(search: String) -> Bool` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L43))
- `public extension Array where Element: Predicated` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L51))
- `func predicated(search: String) -> Bool` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L52))
- `func filter(search: String) -> [Element]` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L56))
- `public func sbjPredicated(_ text: String, search: String) -> Bool` ([source](../Sources/SBJLocalization/Search/SearchProtocol.swift#L62))

## [SBJLocalization/Search/String+Equivalence.swift](../Sources/SBJLocalization/Search/String+Equivalence.swift)

- `public extension String` ([source](../Sources/SBJLocalization/Search/String+Equivalence.swift#L3))
- `func isEquivalent(to other: String?) -> Bool` ([source](../Sources/SBJLocalization/Search/String+Equivalence.swift#L5))

## [SBJLocalization/Symbology/SBJLabeledSymbol.swift](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift)

- `public struct SBJLabeledSymbol: Hashable, Sendable` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L17))
- `public let title: String` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L20))
- `public let symbol: SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L23))
- `public let accessibilityLabel: String?` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L27))
- `public let accessibilityHint: String?` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L31))
- `public init(` ([source](../Sources/SBJLocalization/Symbology/SBJLabeledSymbol.swift#L34))

## [SBJLocalization/Symbology/SBJSymbol+UI.swift](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift)

- `public extension SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L12))
- `var image: Image` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L14))
- `var bundledImageURL: URL?` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L33))
- `public extension Image` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L39))
- `init(symbol: SBJSymbol)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L40))
- `public extension SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L44))
- `var uiImage: UIImage?` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L45))
- `public extension SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L64))
- `var nsImage: NSImage?` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L65))
- `public extension SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L86))
- `var nativeImage: SBJImage?` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L87))
- `public extension Label where Title == Text, Icon == Image` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L97))
- `init(_ title: LocalizedStringKey, symbol: SBJSymbol)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L98))
- `init(_ title: String, symbol: SBJSymbol)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L101))
- `public extension Label where Title == Text, Icon == Image` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L110))
- `init(_ nomenclature: SBJNomenclature)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L113))
- `init(_ definition: SBJLabeledSymbol)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L124))
- `init(_ symbol: SBJSymbol)` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol+UI.swift#L135))

## [SBJLocalization/Symbology/SBJSymbol.swift](../Sources/SBJLocalization/Symbology/SBJSymbol.swift)

- `public enum SBJSymbol: Hashable, Sendable` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol.swift#L5))
- `public var isEmpty: Bool` ([source](../Sources/SBJLocalization/Symbology/SBJSymbol.swift#L10))

## [SBJLocalization/Symbology/SBJSymbolSet.swift](../Sources/SBJLocalization/Symbology/SBJSymbolSet.swift)

- `public protocol SBJSymbolSet` ([source](../Sources/SBJLocalization/Symbology/SBJSymbolSet.swift#L6))
- `public extension SBJSymbolSet` ([source](../Sources/SBJLocalization/Symbology/SBJSymbolSet.swift#L10))
- `static subscript(dynamicMember name: String) -> SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbolSet.swift#L11))

## [SBJLocalization/Symbology/SBJSymbology.swift](../Sources/SBJLocalization/Symbology/SBJSymbology.swift)

- `public enum SBJSymbology: SBJSymbolSet` ([source](../Sources/SBJLocalization/Symbology/SBJSymbology.swift#L8))
- `public static let all: [String: SBJSymbol] = [` ([source](../Sources/SBJLocalization/Symbology/SBJSymbology.swift#L9))
- `public static func disclosure(expanded: Bool) -> SBJSymbol` ([source](../Sources/SBJLocalization/Symbology/SBJSymbology.swift#L41))
- `public enum SBJCommonNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJLocalization/Symbology/SBJSymbology.swift#L47))
- `public static var all: [String: SBJNomenclature]` ([source](../Sources/SBJLocalization/Symbology/SBJSymbology.swift#L48))

## [SBJLocalization/TextFormatting/Array+bulleted.swift](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift)

- `public extension Array where Element == Optional<String>` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L3))
- `func bulleted(_ separator: String = " • ", prefix: String = "") -> String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L4))
- `public extension Array where Element == String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L10))
- `func bulleted(_ separator: String = " • ", prefix: String = "") -> String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L11))
- `public extension Array where Element == Optional<SBJTextPresentable>` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L19))
- `func bulleted(_ separator: String = " • ", prefix: String = "") -> String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L20))
- `public extension Array where Element == SBJTextPresentable` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L26))
- `func bulleted(_ separator: String = " • ", prefix: String = "") -> String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L27))
- `public extension String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L36))
- `var multiLineDescription: String` ([source](../Sources/SBJLocalization/TextFormatting/Array+bulleted.swift#L37))

## [SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift)

- `public extension NumberFormatter` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L3))
- `static func sbjEditing(locale: Locale, integral: Bool = false) -> NumberFormatter` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L5))
- `func sbjDecimal(from text: String) -> Decimal?` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L14))
- `func sbjString(from value: Decimal) -> String` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L18))
- `func sbjInteger<Value: FixedWidthInteger & LosslessStringConvertible>(from text: String, as type: Value.Type = Value.self) -> Value?` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L23))
- `func sbjString<Value: FixedWidthInteger & LosslessStringConvertible>(from value: Value) -> String` ([source](../Sources/SBJLocalization/TextFormatting/NumberFormatter+SBJEditing.swift#L28))

## [SBJLocalization/TextFormatting/SBJNumberFormatStyle.swift](../Sources/SBJLocalization/TextFormatting/SBJNumberFormatStyle.swift)

- `public enum SBJNumberFormatStyle: Sendable, Equatable, Hashable` ([source](../Sources/SBJLocalization/TextFormatting/SBJNumberFormatStyle.swift#L6))
- `public func format(_ value: Double) -> String` ([source](../Sources/SBJLocalization/TextFormatting/SBJNumberFormatStyle.swift#L10))
- `public func appendingNumber(_ number: Int) -> String` ([source](../Sources/SBJLocalization/TextFormatting/SBJNumberFormatStyle.swift#L87))

## [SBJLocalization/TextFormatting/String+Hex.swift](../Sources/SBJLocalization/TextFormatting/String+Hex.swift)

- `public enum SBJHexError: Error, Equatable, LocalizedError` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L3))
- `public var errorDescription: String?` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L7))
- `public extension String` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L17))
- `func sbjHexData() throws -> Data` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L20))
- `func sbjHexToData() -> Data?` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L46))
- `public extension Data` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L51))
- `var isZero: Bool` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L52))
- `var sbjHexDescription: String` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L56))
- `func sbjHexFormat(bytesPerRow: Int = 16, indent: String = "") -> String` ([source](../Sources/SBJLocalization/TextFormatting/String+Hex.swift#L61))

## [SBJLocalization/TextFormatting/String+Parsing.swift](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift)

- `public extension String` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L3))
- `func splitAndTrim(separator s: String = ",") -> [String]` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L4))
- `func limitingExplicitLines(to maxLines: Int?) -> String` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L9))
- `let maxLines,` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L11))
- `var lineCount = 1` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L17))
- `public extension Int` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L31))
- `func signedDescription(apply: Bool = true, zero: Bool = true) -> String` ([source](../Sources/SBJLocalization/TextFormatting/String+Parsing.swift#L32))

## [SBJLocalization/TextFormatting/String+SwiftIdentifier.swift](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift)

- `public extension String` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L4))
- `var swiftIdentifier: String` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L5))
- `let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_"))` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L6))
- `let parts = self.split(whereSeparator:` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L8))
- `var result = parts.enumerated()` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L10))
- `let cleaned = part.unicodeScalars` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L12))
- `let keywords: Set<String> = [` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L33))
- `var isValidCVariableName: Bool` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L47))
- `let regex = "^[a-zA-Z_][a-zA-Z0-9_]*$"` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L48))
- `var sanitizeCVariableName: String` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L52))
- `let trimmed = self.trimmingCharacters(in: .whitespacesAndNewlines)` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L53))
- `var sanitizedName = ""` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L58))
- `let validSubsequentRegex = "[a-zA-Z0-9_]"` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L65))
- `var uncamelCased: String` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L77))
- `let characters = Array(self)` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L79))
- `var result = ""` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L80))
- `let character = characters[index]` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L84))
- `let previous = characters[index - 1]` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L90))
- `let next = index + 1 < characters.endIndex ? characters[index + 1] : nil` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L91))
- `let previousWasSeparator = previous == "_"` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L92))
- `let startsNewWord = character.isUppercase && !previousWasSeparator && (` ([source](../Sources/SBJLocalization/TextFormatting/String+SwiftIdentifier.swift#L93))

## [SBJLocalization/Utilities/CGRect+ApproximateEquality.swift](../Sources/SBJLocalization/Utilities/CGRect+ApproximateEquality.swift)

- `public extension CGRect` ([source](../Sources/SBJLocalization/Utilities/CGRect+ApproximateEquality.swift#L4))
- `func isApproximatelyEqual(to other: CGRect, tolerance: CGFloat) -> Bool` ([source](../Sources/SBJLocalization/Utilities/CGRect+ApproximateEquality.swift#L5))

## [SBJLocalization/Utilities/CaseIterable+Options.swift](../Sources/SBJLocalization/Utilities/CaseIterable+Options.swift)

- `public func sbjCaseIterableOptions<Value>(for type: Value.Type) -> [Value]?` ([source](../Sources/SBJLocalization/Utilities/CaseIterable+Options.swift#L3))

## [SBJLocalization/Utilities/Collection+Second.swift](../Sources/SBJLocalization/Utilities/Collection+Second.swift)

- `public extension Collection` ([source](../Sources/SBJLocalization/Utilities/Collection+Second.swift#L1))
- `var second: Element?` ([source](../Sources/SBJLocalization/Utilities/Collection+Second.swift#L2))

## [SBJLocalization/Utilities/Dictionary+SBJReplaceKey.swift](../Sources/SBJLocalization/Utilities/Dictionary+SBJReplaceKey.swift)

- `public extension Dictionary` ([source](../Sources/SBJLocalization/Utilities/Dictionary+SBJReplaceKey.swift#L3))
- `mutating func sbjReplaceKey(_ oldKey: Key, with newKey: Key) -> Bool` ([source](../Sources/SBJLocalization/Utilities/Dictionary+SBJReplaceKey.swift#L7))

## [SBJLocalization/Utilities/Comparable+Clamped.swift](../Sources/SBJLocalization/Utilities/Comparable+Clamped.swift)

- `public extension Comparable` ([source](../Sources/SBJLocalization/Utilities/Comparable+Clamped.swift#L1))
- `func clamped(to range: ClosedRange<Self>) -> Self` ([source](../Sources/SBJLocalization/Utilities/Comparable+Clamped.swift#L3))

## [SBJLocalization/Utilities/FixedWidthInteger+SingleBit.swift](../Sources/SBJLocalization/Utilities/FixedWidthInteger+SingleBit.swift)

- `public extension FixedWidthInteger` ([source](../Sources/SBJLocalization/Utilities/FixedWidthInteger+SingleBit.swift#L3))
- `var singleBitValue: Self?` ([source](../Sources/SBJLocalization/Utilities/FixedWidthInteger+SingleBit.swift#L4))

## [SBJLocalization/Utilities/SBJArray+Ordering.swift](../Sources/SBJLocalization/Utilities/SBJArray+Ordering.swift)

- `public extension Array where Element: Comparable` ([source](../Sources/SBJLocalization/Utilities/SBJArray+Ordering.swift#L2))
- `func firstOutOfOrderIndex(direction: SBJSortDirection) -> Int?` ([source](../Sources/SBJLocalization/Utilities/SBJArray+Ordering.swift#L5))

## [SBJLocalization/Utilities/SBJCollectionOrdering.swift](../Sources/SBJLocalization/Utilities/SBJCollectionOrdering.swift)

- `public enum SBJSortDirection: String, Codable, Sendable, Equatable` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionOrdering.swift#L2))
- `public enum SBJDictionarySortBy: String, Codable, Sendable, Equatable` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionOrdering.swift#L8))

## [SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift)

- `public extension Set where Element: Comparable` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L4))
- `func sortedForPresentation(direction: SBJSortDirection) -> [Element]` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L5))
- `public extension Dictionary where Key: Comparable` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L14))
- `func sortedForPresentation(direction: SBJSortDirection) -> [Element]` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L15))
- `public extension Dictionary where Key: Comparable, Value: Comparable` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L24))
- `func sortedForPresentation(` ([source](../Sources/SBJLocalization/Utilities/SBJCollectionPresentationSorting.swift#L25))

## [SBJLocalization/Utilities/Set+SBJReplace.swift](../Sources/SBJLocalization/Utilities/Set+SBJReplace.swift)

- `public extension Set` ([source](../Sources/SBJLocalization/Utilities/Set+SBJReplace.swift#L3))
- `mutating func sbjReplace(_ oldValue: Element, with newValue: Element) -> Bool` ([source](../Sources/SBJLocalization/Utilities/Set+SBJReplace.swift#L10))

## [SBJLocalization/Utilities/String+TokenSubstitution.swift](../Sources/SBJLocalization/Utilities/String+TokenSubstitution.swift)

- `public extension String` ([source](../Sources/SBJLocalization/Utilities/String+TokenSubstitution.swift#L3))
- `func replacingOccurrences(using replacements: [String: String]) -> String` ([source](../Sources/SBJLocalization/Utilities/String+TokenSubstitution.swift#L11))

## [SBJLocalization/Utilities/UUID+SBJ.swift](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift)

- `public extension UUID` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L3))
- `static let sbjZero = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L5))
- `var sbjIsZero: Bool` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L8))
- `public extension String` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L11))
- `var sbjUUID: UUID?` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L16))
- `init?(sbjBytes bytes: Data)` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L36))
- `init(sbjZeroPaddedBytes bytes: Data)` ([source](../Sources/SBJLocalization/Utilities/UUID+SBJ.swift#L43))

