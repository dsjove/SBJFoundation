# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift)

- `public struct SBJAssistantDocument<Root>` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))
- `public let revision: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))
- `public let model: Root` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))
- `public let allowsEditing: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))
- `public init(id: String, revision: Int, model: Root, allowsEditing: Bool)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantDocument.swift))

## [SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift)

- `public struct SBJAssistantDiagnostic: Sendable, Equatable, Codable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public enum Category: String, Codable, CaseIterable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public enum Phase: String, Codable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public enum Outcome: String, Codable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let code: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let category: Category` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let phase: Phase` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let outcome: Outcome` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public init(code: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public struct SBJAssistantFeedbackEvent: Codable, Identifiable, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public typealias Category = SBJAssistantDiagnostic.Category` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public typealias Phase = SBJAssistantDiagnostic.Phase` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public typealias Outcome = SBJAssistantDiagnostic.Outcome` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let schemaVersion: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let id: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let timestamp: Date` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let turnID: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let documentRevision: Int` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public let diagnostic: SBJAssistantDiagnostic` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public final class SBJAssistantFeedback` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public var isEnabled = false` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public private(set) var events: [SBJAssistantFeedbackEvent] = []` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public init()` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public func record(event: SBJAssistantDiagnostic, turnID: UUID, revision: Int)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public func recordCorrection(turnID: UUID, revision: Int,` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public func deleteAll()` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))
- `public var exportJSON: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantFeedback.swift))

## [SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift)

- `public struct SBJAssistantMessage: Identifiable, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public enum Speaker: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public let id: UUID` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public let speaker: Speaker` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public let text: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public init(id: UUID = UUID(), speaker: Speaker, text: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `public extension SBJAssistantMessage.Speaker` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))
- `var nomenclature: SBJNomenclature` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantMessage.swift))

## [SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift)

- `public struct SBJAssistantShortcut: Identifiable, Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift))
- `public let reply: String` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift))
- `public init(id: String, title: String, reply: String)` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantShortcut.swift))

## [SBJStructuredAI/Core/Conversation/SBJAssistantState.swift](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift)

- `public enum SBJAssistantState: Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift))
- `public var isVisible: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift))
- `public var canChat: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift))
- `public var showsProgress: Bool` ([source](../Sources/SBJStructuredAI/Core/Conversation/SBJAssistantState.swift))

## [SBJStructuredAI/Core/SBJAIAvailability.swift](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift)

- `public enum SBJAIModel` (separate compiler-guarded declarations; noAI only on unsupported builds; noAI, system, privateCloudCompute, url on backend-capable builds; native model injection via `.model(...)` requires OS 27, and is represented by `.injectedModel` on supported builds)
- `SBJAIModel.enabled: Bool` is available on all builds; false for `.noAI`.
- `public static var supportsBackend: Bool` (legacy-safe runtime gate)
- `makeAssistant(..., model: SBJAIModel, ...) async throws` resolves and prepares the selected model. The system-only overload remains synchronous. `.noAI` returns nil without loading a model or reading the snapshot; its state is `.unsupported` and visibility is false.
- `SBJAIModelPreparing` and `SBJAIModelMetrics` are optional model capabilities.
- `LanguageModel.tokenCount(for:) async throws -> Int?` and `contextCapacity() async throws -> Int?` report native metrics when available.
- `.url(URL)` validates the resource directory and throws until CoreAI is linked.
- `public static func state(for model: SBJAIModel) -> SBJAssistantState`
- `public static func isVisible(for model: SBJAIModel) -> Bool`
- `public enum SBJAIAvailability` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))
- `public static var isVisible: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))
- `public static func makeAssistant<Root>(` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))
- `public static var state: SBJAssistantState` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))
- `public static func message(for state: SBJAssistantState) -> String?` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))
- `public static func classify(_ availability: SystemLanguageModel.Availability) -> SBJAssistantState` ([source](../Sources/SBJStructuredAI/Core/SBJAIAvailability.swift))

## [SBJStructuredAI/Core/SBJAssistantCoordinating.swift](../Sources/SBJStructuredAI/Core/SBJAssistantCoordinating.swift)

- `public protocol SBJAssistantCoordinating: AnyObject` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantCoordinating.swift))

## [SBJStructuredAI/Core/SBJAssistantPresenting.swift](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift)

- `public protocol SBJAssistantPresenting: AnyObject` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `public extension SBJAssistantPresenting` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var availabilityProviderName: String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `func availabilityMessage(for state: SBJAssistantState) -> String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var isPersisting: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var frameworkDiagnostics: [String]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var frameworkTranscript: String?` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var canPrintInstructions: Bool` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `func printInstructions()` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var shortcuts: [SBJAssistantShortcut]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `func selectShortcut(_ shortcut: SBJAssistantShortcut)` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `func displayError(_ message: String) -> String` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var exportText: String` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `var lines: [String] = ["Assistant Conversation", ""]` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))
- `let speaker = message.speaker.nomenclature.title` ([source](../Sources/SBJStructuredAI/Core/SBJAssistantPresenting.swift))

## [SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift)

- `public enum SBJSemanticReadResult: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public enum State: String, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public enum KeyAction: String, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct MemberKey: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let key: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let title: String?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct CollectionKeys: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let members: [MemberKey]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let unaddressableCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct MemberRequest: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let action: KeyAction` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let keyPosition: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let available: CollectionKeys` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let reason: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct ReadValue: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let value: SBJSemanticValue` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let count: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct Count: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let count: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public enum Child: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public struct Children: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let members: [Child]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let total: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let nextOffset: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let state: State?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))
- `public let memberCount: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadResult.swift))

## [SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift)

- `public enum SBJSemanticReadOperation: String, CaseIterable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public enum SBJSemanticReadError: LocalizedError, Equatable, Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public var errorDescription: String?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public enum SBJSemanticKey: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public struct SBJSemanticReadSnapshot: Sendable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public struct Entry: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let path: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let title: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let swiftType: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let kind: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let aliases: [String]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let depth: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let position: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let childCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let count: Int?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let rootType: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public let entries: [Entry]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public var declarationCount: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public var maximumDepth: Int` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public init<Root>(instance: Root, traversalOptions: SBJTraversalOptions = .all) throws` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public func structuralDescription() -> String` ([source](../Sources/SBJStructuredAI/Core/StructuralEncoding/ExpandedKeyPaths/SBJExpandedKeyPathSchema.swift))
- `public func modelQuery(_ operation: SBJSemanticReadOperation, keyPath: [SBJSemanticKey],` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))
- `public var paths: [String]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticReadSnapshot.swift))

## [SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift)

- `public indirect enum SBJSemanticValue: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift))
- `public subscript(key: String) -> Self?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift))
- `public var elements: [Self]?` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJSemanticValue.swift))

## [SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift)

- `public struct SBJFieldChangeSummary: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public let field: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public let oldValue: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public let proposedValue: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public init(field: String, oldValue: String, proposedValue: String)` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public struct SBJStructuralChangeSummary: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public let id: String` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public let changes: [SBJFieldChangeSummary]` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))
- `public init(id: String, changes: [SBJFieldChangeSummary])` ([source](../Sources/SBJStructuredAI/Core/Semantics/SBJStructuralChangeSummary.swift))

## [SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift)

- `public struct SBJAssistantView<Header: View, InputAccessory: View>: View` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))
- `public let assistant: any SBJAssistantPresenting` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))
- `public extension SBJAssistantView where Header == EmptyView, InputAccessory == EmptyView` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))
- `init(assistant: any SBJAssistantPresenting, options: SBJAssistantViewOptions = .init())` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantView.swift))

## [SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift)

- `public struct SBJAssistantViewOptions: Sendable, Equatable` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasSpeechToggle: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasMicrophoneToggle: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasDiagnostics: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasShareDialog: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasFeedbackDialog: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var simpleCommands: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public var hasResetButton: Bool` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/AssistantView/SBJAssistantViewOptions.swift))

## [SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift)

- `public struct SBJAssistantAvailabilityView: View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))
- `public let state: SBJAssistantState` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))
- `public let providerName: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))
- `public let message: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))
- `public init(state: SBJAssistantState, providerName: String? = nil, message: String? = nil)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantAvailabilityView.swift))

## [SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift)

- `public struct SBJAssistantFeedbackView: View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift))
- `public init(` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift))
- `public var body: some View` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantFeedbackView.swift))

## [SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift)

- `public enum SBJAssistantNomenclature: SBJNomenclatureSet` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift))
- `public static let all: [String: SBJNomenclature] = [` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantNomenclature.swift))

## [SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift)

- `public final class SBJAssistantSpeechController` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public private(set) var isListening = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public private(set) var transcript = ""` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public private(set) var errorMessage: String?` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public var speaksResponses = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public init()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func start() async` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func stop()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func reset()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func speak(_ text: String)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public final class SBJAssistantSpeechController` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public let isListening = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public let transcript = ""` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public let errorMessage: String? = "Unsupported"` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public var speaksResponses = false` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public init()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func start() async` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func reset()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func stop()` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))
- `public func speak(_: String)` ([source](../Sources/SBJStructuredAI/Presentation/SBJAssistantSpeechController.swift))


## Structural encoding strategies

Choose the communication format independently of `SBJAIModel` using the
`structuralEncoding:` argument to either assistant factory. The default is
`SBJJSONSchemaStructuralEncoding()` with size-saving references enabled. The expanded complete listing remains available explicitly.

```swift
structuralEncoding: SBJJSONSchemaStructuralEncoding()
// or, without references:
structuralEncoding: SBJJSONSchemaStructuralEncoding(useReferences: false)
// or:
structuralEncoding: SBJExpandedKeyPathEncoding()
// or:
structuralEncoding: SBJYAMLStructuralEncoding(useAnchors: false)
// or:
structuralEncoding: SBJYAMLStructuralEncoding(useAnchors: true)
```

Each conforms to `SBJStructuralEncoding`, with separate schema, path, optional read and
document guidance; schema encoding; document encoding; and read-result
encoding. The common session policy is assembled using the selected strategy.
`instructions`, `baseInstructions(domain:allowsMutation:)` and `completeInstructions(domain:snapshot:allowsMutation:)`
remain public inspection conveniences, not overridable protocol requirements. The public snapshot exposes `schemaRoot` and `documentValue` so
external implementations can work without FoundationModels. `SBJSemanticReadResult.renderPrompt(valueEncoder:)` is public for reusing the default result envelope. Read failures and mutation resolution failures are rendered by the selected strategy. Native applied/rejected/count outcomes retain their fixed contract. Tool argument
schemas, canonical path resolution, and edit approval are unchanged.
The JSON Schema strategy emits compact draft 2020-12 schema syntax, without fundamental value types. It uses `description` for aliases, `required` for optional field presence, `anyOf` with null for inner optional wrappers, and `additionalProperties` for dictionary and set discovery. The `x-set` annotation retains the existing set path convention. `$defs` and `$ref` reuse identical emitted bodies when this saves UTF-8 bytes; reference names are derived from body type names. Pass `useReferences: false` to fully expand. The live value renderer and native tool contracts are unchanged.

The YAML strategy uses a document mapping with compound tags and alias comments;
its optional anchors mapping reuses identical non-leaf field bodies independently of Swift type and reference-site names, tags and aliases. Container tags precede keys. The YAML document encoding is a
semantic projection, not a persistence format. By default only the declared
schema is sent initially, and document data is read through tools. Set
`includeDocumentInInstructions: true` on any strategy to also provide the
current semantic snapshot (increases context usage). Tools remain authoritative.
The diagnostics identify the strategy and encoded sizes and report elapsed
request duration and the reflected error on failed requests.


Session instructions permit ordinary domain conversation and apply key-path output rules only to explicit key-path requests. Built-in instructions contain no illustrative schema examples. Mutation guidance is included only when the document is editable, its root supports mutation, and a persistence callback is supplied (the same policy as mutation tool registration). Public instruction inspection conveniences default to read-only guidance; pass `allowsMutation: true` to inspect editable-session instructions.

`SBJKeyPathSchema.Node.bodyTypeName` is optional descriptive metadata, defaulting to nil for manually constructed nodes. It identifies the unwrapped body type for reusable definition labels; it is not part of YAML anchor equivalence or key paths. Framework diagnostics include actual native tool definitions and direct execution summaries for each inference attempt, including zero-call attempts. Standalone tool token estimates need not sum to the combined estimate.
