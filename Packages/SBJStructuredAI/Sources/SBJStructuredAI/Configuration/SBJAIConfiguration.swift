import Foundation
#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import FoundationModels
#endif

/// Provider selection is expressible even on platforms without native inference.
public enum SBJLanguageModel {
    case none
    case system
    case privateCloudCompute
    case resource(URL)
    case provider(any SBJAIProvider)

    #if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
    case injected(NativeModel)

    /// Opaque storage avoids exposing an OS-27 type on earlier deployment targets.
    public struct NativeModel {
        let instance: Any
        let availability: @MainActor () -> SBJAIAvailability

        fileprivate init(instance: Any, availability: @escaping @MainActor () -> SBJAIAvailability) {
            self.instance = instance
            self.availability = availability
        }
    }

    @available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
    public static func native(
        _ model: any LanguageModel,
        availability: @escaping @MainActor () -> SBJAIAvailability = { .ready }
    ) -> Self {
        .injected(.init(instance: model, availability: availability))
    }
    #endif
}

public enum SBJAIAvailability: Sendable, Equatable {
    case unsupported
    case disabled
    case unavailable
    case ready
}

public enum SBJAICommunication: Sendable, Equatable {
    /// Explicitly selected framework-managed structured exchanges.
    case guided
    /// Provider-managed tool communication where supported. The default and
    /// baseline for Apple models, using FoundationModels native tools.
    case autonomous
}

public enum SBJAIEncoding: Sendable {
    case yaml(anchors: Bool)
    case jsonSchema
    case expandedPaths
}

/// Initial disclosure of static declarations only. Runtime data is always requested on demand.
public enum SBJAIInitialSchema: Sendable, Equatable {
    /// Static application terminology in session instructions; no declaration IDs or runtime values.
    case dataDefinition
    case discovery
    /// Declaration depth, with immediate root declarations at depth 1. Must be positive.
    case outline(depth: Int)
    /// Complete declaration topology with abbreviated structural metadata.
    case catalog
    /// Complete static structural metadata, subject to the independent nomenclature policy.
    case complete
    /// Select a coherent projection within provider resources and dialog needs.
    case automatic
}

/// Independent data-definition disclosure options. Primary names are always included.
/// Structural definitions retain hierarchy; dictionaries consolidate identical meanings.
public struct SBJAIDataDefinition: Sendable, Equatable {
    public let aliases: Bool
    public let summary: Bool
    public let description: Bool
    public let structural: Bool
    /// Include static enum case names and their selected nomenclature (off by default).
    public let enumValues: Bool

    public init(aliases: Bool = true, summary: Bool = false, description: Bool = false, structural: Bool = false, enumValues: Bool = false) {
        self.aliases = aliases
        self.summary = summary
        self.description = description
        self.structural = structural
        self.enumValues = enumValues
    }
}

/// Initial static nomenclature for declarations selected by the schema policy.
/// DataDefinition has its own independent options.
public enum SBJAINomenclatureDisclosure: Sendable, Equatable {
    case onDemand
    /// Declared titles and aliases.
    case essential
    /// All declared nomenclature.
    case complete
    /// Prioritize titles and aliases; adapt supplementary detail to the model and resources.
    case automatic
}

/// Immutable policy; changing it requires constructing another assistant.
public struct SBJAIConfiguration {
    public let model: SBJLanguageModel
    public let isEnabled: Bool
    public let communication: SBJAICommunication
    public let initialSchema: SBJAIInitialSchema
    public let dataDefinition: SBJAIDataDefinition
    public let nomenclature: SBJAINomenclatureDisclosure
    public let encoding: SBJAIEncoding
    public let domainInstructions: String
    public let verbosity: SBJAIVerbosity
    public let includesInstructionExamples: Bool

    public init(
        model: SBJLanguageModel = .system,
        isEnabled: Bool = true,
        communication: SBJAICommunication = .autonomous,
        initialSchema: SBJAIInitialSchema = .automatic,
        dataDefinition: SBJAIDataDefinition = .init(),
        nomenclature: SBJAINomenclatureDisclosure = .essential,
        encoding: SBJAIEncoding = .yaml(anchors: false),
        domainInstructions: String = "",
        verbosity: SBJAIVerbosity = .concise,
        includesInstructionExamples: Bool = false
    ) {
        self.model = model
        self.isEnabled = isEnabled
        self.communication = communication
        self.initialSchema = initialSchema
        self.dataDefinition = dataDefinition
        self.nomenclature = nomenclature
        self.encoding = encoding
        self.domainInstructions = domainInstructions
        self.verbosity = verbosity
        self.includesInstructionExamples = includesInstructionExamples
    }
}

public enum SBJAIVerbosity: Sendable {
    case concise
    case standard
    case detailed
}

public enum SBJAIError: Error, Equatable {
    case notImplemented
    case resourceLoadingNotSupported
    case modelUnavailable(SBJAIAvailability)
    case operationInProgress
    case unsupportedModelInput
    case unexpectedModelOutput
    case missingInstructions
    case contextLimit
    case communicationLimit
    case executionEvidenceLimit
}

extension SBJAIError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .contextLimit: "The model context cannot accommodate the request and required structural information. Try a smaller request or reset the conversation."
        case .executionEvidenceLimit: "An operation returned an authoritative receipt, but the model could not accept its evidence. Inspect the execution audit before issuing another request."
        case .communicationLimit: "Structural communication reached its exchange or resource limit. Try a more focused request."
        case .unsupportedModelInput: "The selected provider cannot accept this communication configuration."
        case .unexpectedModelOutput: "The provider returned an invalid or unexpected response."
        case .missingInstructions: "Session instructions are missing."
        case .notImplemented: "This functionality is not implemented."
        case .resourceLoadingNotSupported: "Loading a model from a resource URL is not supported."
        case .modelUnavailable(let availability): "The model is not available (\(availability))."
        case .operationInProgress: "An assistant operation is already in progress."
        }
    }
}
