import SBJStructuredSemantics

/// How the assistant establishes shared domain knowledge. In every mode, the
/// model combines its inherent knowledge with application semantics; structure
/// and current state retain their independent authority.
public struct SBJAIKnowledgeIntegration: Sendable, Equatable {
    public enum InitialDisclosure: Sendable, Equatable {
        /// Prefer vocabulary; use on-demand discovery when resources require it.
        case vocabularyPreferred(options: SBJDataDefinitionOptions = .init())
        /// Select vocabulary without automatic substitution if it cannot fit.
        case vocabulary(options: SBJDataDefinitionOptions = .init())
        /// Learn declared meaning and relationships on demand.
        case discovery
        /// Explicit bounded declaration hierarchy.
        case outline(depth: Int, nomenclature: SBJAINomenclatureDisclosure = .essential)
        /// Explicit complete topology with abbreviated metadata.
        case catalog(nomenclature: SBJAINomenclatureDisclosure = .essential)
        /// Explicit complete static declaration disclosure.
        case complete(nomenclature: SBJAINomenclatureDisclosure = .complete)
    }

    public let initialDisclosure: InitialDisclosure

    /// Default for Apple on-device inference with a large SBJStructure domain.
    /// Other applications or providers may select any supported disclosure policy.
    public init(initialDisclosure: InitialDisclosure = .vocabulary()) {
        self.initialDisclosure = initialDisclosure
    }
}

// Internal mapping to the concrete projection/resource contract. These
// are derived from the single public selection, not separate policy inputs.
extension SBJAIKnowledgeIntegration {
    var schema: SBJAIInitialSchema {
        switch initialDisclosure {
        case .vocabularyPreferred: .automatic
        case .vocabulary: .dataDefinition
        case .discovery: .discovery
        case .outline(let depth, _): .outline(depth: depth)
        case .catalog: .catalog
        case .complete: .complete
        }
    }

    var vocabularyOptions: SBJDataDefinitionOptions? {
        switch initialDisclosure {
        case .vocabularyPreferred(let options), .vocabulary(let options): options
        default: nil
        }
    }

    var nomenclature: SBJAINomenclatureDisclosure {
        switch initialDisclosure {
        case .outline(_, let policy), .catalog(let policy), .complete(let policy): policy
        default: .essential
        }
    }
}
