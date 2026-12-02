# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift)

- `public struct SBJAssistantDocument<Root>` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L3))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L4))
- `public let revision: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L5))
- `public let model: Root` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L6))
- `public let allowsEditing: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L7))
- `public init(id: String, revision: Int, model: Root, allowsEditing: Bool)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift#L9))

## [SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift)

- `public struct SBJAssistantDiagnostic: Sendable, Equatable, Codable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L9))
- `public enum Category: String, Codable, CaseIterable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L10))
- `public enum Phase: String, Codable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L15))
- `public enum Outcome: String, Codable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L18))
- `public let code: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L22))
- `public let category: Category` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L23))
- `public let phase: Phase` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L24))
- `public let outcome: Outcome` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L25))
- `public init(code: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L29))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L45))
- `public struct SBJAssistantFeedbackEvent: Codable, Identifiable, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L61))
- `public typealias Category = SBJAssistantDiagnostic.Category` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L62))
- `public typealias Phase = SBJAssistantDiagnostic.Phase` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L63))
- `public typealias Outcome = SBJAssistantDiagnostic.Outcome` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L64))
- `public let schemaVersion: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L66))
- `public let id: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L67))
- `public let timestamp: Date` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L68))
- `public let turnID: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L69))
- `public let documentRevision: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L70))
- `public let diagnostic: SBJAssistantDiagnostic` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L71))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L73))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L88))
- `public final class SBJAssistantFeedback` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L116))
- `public var isEnabled = false` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L117))
- `public private(set) var events: [SBJAssistantFeedbackEvent] = []` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L120))
- `public init()` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L122))
- `public func record(event: SBJAssistantDiagnostic, turnID: UUID, revision: Int)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L124))
- `public func recordCorrection(turnID: UUID, revision: Int,` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L129))
- `public func deleteAll()` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L143))
- `public var exportJSON: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift#L146))

## [SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift)

- `public struct SBJAssistantMessage: Identifiable, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L6))
- `public enum Speaker: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L7))
- `public let id: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L14))
- `public let speaker: Speaker` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L15))
- `public let text: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L16))
- `public init(id: UUID = UUID(), speaker: Speaker, text: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L18))
- `public extension SBJAssistantMessage.Speaker` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L26))
- `var nomenclature: SBJNomenclature` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift#L27))

## [SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift)

- `public struct SBJAssistantShortcut: Identifiable, Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift#L5))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift#L6))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift#L7))
- `public let reply: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift#L8))
- `public init(id: String, title: String, reply: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift#L10))

## [SBJStructuredAI/Core/Conversation/SBJAssistantState.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift)

- `public enum SBJAssistantState: Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift#L4))
- `public var isVisible: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift#L11))
- `public var canChat: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift#L12))
- `public var showsProgress: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift#L13))

## [SBJStructuredAI/Core/SBJAIAvailability.swift](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift)

- `public enum SBJAIModel` (separate compiler-guarded declarations; noAI only on unsupported builds; noAI, system, privateCloudCompute, url on backend-capable builds; native model injection via `.model(...)` requires OS 27, and is represented by `.injectedModel` on supported builds)
- `public static var supportsBackend: Bool` (legacy-safe runtime gate)
- `makeAssistant(..., model: SBJAIModel, ...) async throws` resolves and prepares the selected model. The system-only overload remains synchronous. `.noAI` returns nil without loading a model or reading the snapshot; its state is `.unsupported` and visibility is false.
- `SBJAIModelPreparing` and `SBJAIModelMetrics` are optional model capabilities.
- `LanguageModel.tokenCount(for:) async throws -> Int?` and `contextCapacity() async throws -> Int?` report native metrics when available.
- `.url(URL)` validates the resource directory and throws until CoreAI is linked.
- `public static func state(for model: SBJAIModel) -> SBJAssistantState`
- `public static func isVisible(for model: SBJAIModel) -> Bool`
- `public enum SBJAIAvailability` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L8))
- `public static var isVisible: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L9))
- `public static func makeAssistant<Root>(` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L15))
- `public static var state: SBJAssistantState` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L35))
- `public static func message(for state: SBJAssistantState) -> String?` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L45))
- `public static func classify(_ availability: SystemLanguageModel.Availability) -> SBJAssistantState` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift#L58))

## [SBJStructuredAI/Core/SBJAssistantCoordinating.swift](../Sources/SBJStructuredAI/Core/SBJAssistantCoordinating.swift)

- `public protocol SBJAssistantCoordinating: AnyObject` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantCoordinating.swift#L4))

## [SBJStructuredAI/Core/SBJAssistantPresenting.swift](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift)

- `public protocol SBJAssistantPresenting: AnyObject` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L6))
- `public extension SBJAssistantPresenting` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L46))
- `var availabilityProviderName: String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L47))
- `func availabilityMessage(for state: SBJAssistantState) -> String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L48))
- `var isPersisting: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L49))
- `var frameworkDiagnostics: [String]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L50))
- `var frameworkTranscript: String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L51))
- `var canPrintInstructions: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L52))
- `func printInstructions()` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L53))
- `var shortcuts: [SBJAssistantShortcut]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L54))
- `func selectShortcut(_ shortcut: SBJAssistantShortcut)` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L55))
- `func displayError(_ message: String) -> String` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L56))
- `var exportText: String` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L59))
- `var lines: [String] = ["Assistant Conversation", ""]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L60))
- `let speaker = message.speaker.nomenclature.title` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift#L62))

## [SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift)

- `public enum SBJSemanticReadResult: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L5))
- `public enum State: String, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L6))
- `public enum KeyAction: String, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L10))
- `public struct MemberKey: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L14))
- `public let key: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L15))
- `public let title: String?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L16))
- `public struct CollectionKeys: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L19))
- `public let members: [MemberKey]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L20))
- `public let unaddressableCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L21))
- `public struct MemberRequest: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L24))
- `public let action: KeyAction` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L25))
- `public let keyPosition: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L26))
- `public let available: CollectionKeys` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L27))
- `public let reason: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L28))
- `public struct ReadValue: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L31))
- `public let value: SBJSemanticValue` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L32))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L33))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L34))
- `public let count: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L35))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L36))
- `public struct Count: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L39))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L40))
- `public let count: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L41))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L42))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L43))
- `public enum Child: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L46))
- `public struct Children: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L51))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L52))
- `public let members: [Child]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L53))
- `public let total: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L54))
- `public let nextOffset: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L55))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L56))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift#L57))

## [SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift)

- `public enum SBJSemanticReadOperation: String, CaseIterable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L5))
- `public enum SBJSemanticReadError: LocalizedError, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L9))
- `public var errorDescription: String?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L15))
- `public enum SBJSemanticKey: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L26))
- `public struct SBJSemanticReadSnapshot: Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L35))
- `public struct Entry: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L37))
- `public let path: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L39))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L40))
- `public let swiftType: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L41))
- `public let kind: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L42))
- `public let aliases: [String]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L43))
- `public let depth: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L44))
- `public let position: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L46))
- `public let childCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L47))
- `public let count: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L48))
- `public let rootType: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L95))
- `public let entries: [Entry]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L97))
- `public var declarationCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L100))
- `public var maximumDepth: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L101))
- `public init<Root>(instance: Root, traversalOptions: SBJTraversalOptions = .all) throws` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L103))
- `public func structuralDescription() -> String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L131))
- `public func modelQuery(_ operation: SBJSemanticReadOperation, keyPath: [SBJSemanticKey],` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L146))
- `public var paths: [String]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift#L473))

## [SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift)

- `public indirect enum SBJSemanticValue: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift#L8))
- `public subscript(key: String) -> Self?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift#L13))
- `public var elements: [Self]?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift#L18))

## [SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift)

- `public struct SBJFieldChangeSummary: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L4))
- `public let field: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L5))
- `public let oldValue: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L6))
- `public let proposedValue: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L7))
- `public init(field: String, oldValue: String, proposedValue: String)` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L9))
- `public struct SBJStructuralChangeSummary: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L16))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L17))
- `public let changes: [SBJFieldChangeSummary]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L18))
- `public init(id: String, changes: [SBJFieldChangeSummary])` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift#L20))

## [SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift)

- `public struct SBJAssistantView<Header: View, InputAccessory: View>: View` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L10))
- `public let assistant: any SBJAssistantPresenting` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L11))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L22))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L45))
- `public extension SBJAssistantView where Header == EmptyView, InputAccessory == EmptyView` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L207))
- `init(assistant: any SBJAssistantPresenting, options: SBJAssistantViewOptions = .init())` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift#L208))

## [SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift)

- `public struct SBJAssistantViewOptions: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L4))
- `public var hasSpeechToggle: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L5))
- `public var hasMicrophoneToggle: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L6))
- `public var hasDiagnostics: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L7))
- `public var hasShareDialog: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L8))
- `public var hasFeedbackDialog: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L10))
- `public var simpleCommands: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L11))
- `public var hasResetButton: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L13))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift#L15))

## [SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift)

- `public struct SBJAssistantAvailabilityView: View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L4))
- `public let state: SBJAssistantState` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L5))
- `public let providerName: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L6))
- `public let message: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L7))
- `public init(state: SBJAssistantState, providerName: String? = nil, message: String? = nil)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L8))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift#L14))

## [SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift)

- `public struct SBJAssistantFeedbackView: View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift#L11))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift#L19))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift#L31))

## [SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift)

- `public enum SBJAssistantNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift#L6))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift#L7))

## [SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift)

- `public final class SBJAssistantSpeechController` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L12))
- `public private(set) var isListening = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L13))
- `public private(set) var transcript = ""` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L14))
- `public private(set) var errorMessage: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L15))
- `public var speaksResponses = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L16))
- `public init()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L20))
- `public func start() async` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L28))
- `public func stop()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L88))
- `public func reset()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L100))
- `public func speak(_ text: String)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L107))
- `public final class SBJAssistantSpeechController` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L118))
- `public let isListening = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L119))
- `public let transcript = ""` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L120))
- `public let errorMessage: String? = "Unsupported"` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L121))
- `public var speaksResponses = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L122))
- `public init()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L124))
- `public func start() async` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L125))
- `public func reset()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L126))
- `public func stop()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L127))
- `public func speak(_: String)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift#L128))


## Structural encoding strategies

Choose the communication format independently of `SBJAIModel` using the
`structuralEncoding:` argument to either assistant factory. The default is
`SBJExpandedKeyPathEncoding()` and retains the original complete listing.

```swift
structuralEncoding: SBJExpandedKeyPathEncoding()
// or:
structuralEncoding: SBJYAMLStructuralEncoding(useAnchors: false)
// or:
structuralEncoding: SBJYAMLStructuralEncoding(useAnchors: true)
```

Each conforms to `SBJStructuralEncoding`, with separate schema, path, read and
value instructions; schema encoding; document encoding; and read-result
encoding. The public snapshot exposes `schemaRoot` and `documentValue` so
external implementations can work without FoundationModels. Tool argument
schemas, canonical path resolution, and edit approval are unchanged.
The YAML strategy uses a document mapping with compound tags and alias comments;
its optional anchors mapping reuses identical non-leaf field bodies. The YAML document encoding is a
semantic projection, not a persistence format. By default only the declared
schema is sent initially, and document data is read through tools. Set
`includeDocumentInInstructions: true` on either strategy to also provide the
current semantic snapshot (increases context usage). Tools remain authoritative.
The diagnostics identify the strategy and encoded sizes and report elapsed
request duration and the reflected error on failed requests.
