import SBJStructuredSemantics

/// Selects static knowledge and teaches its interpretation. It never resolves
/// free-form language, reads an instance, executes a tool or performs inference.
struct SBJKnowledgeIntegrationStrategy {
    let configuration: SBJAIKnowledgeIntegration

    var automatic: Bool { configuration.schema == .automatic }
    var nomenclature: SBJAINomenclatureDisclosure {
        configuration.nomenclature == .automatic ? .essential : configuration.nomenclature
    }

    func candidates(recovering: Bool) -> [SBJAIInitialSchema] {
        guard automatic else { return [configuration.schema] }
        // Do not repeatedly substitute larger, overlapping structural projections
        // for a rejected vocabulary projection. Discovery supplies missing meaning.
        return recovering ? [.discovery] : [.dataDefinition, .discovery]
    }

    func definition(schema: SBJAIInitialSchema, projection: SBJStaticSchemaProjection) -> SBJProjectedDataDefinition? {
        guard schema == .dataDefinition, let options = configuration.vocabularyOptions else { return nil }
        return projection.dataDefinition(options: options)
    }

    func definitionContribution(_ definition: SBJProjectedDataDefinition, encoded: SBJEncodedEvidence) -> String {
        let shape = definition.options.structural ? "Declared hierarchy only." : "Primary names and selected nomenclature; no implied relationships."
        let completeness = definition.isCatalogTruncated ? " Incomplete catalog; discover omitted declarations." : ""
        return "DataDefinition (static vocabulary): \(shape)\(completeness)\n" + encoded.text
    }

	/// Orient the path dialogue to the actual root and disclosed vocabulary.
	func pathGuidance(
		capabilities: SBJAIInstructions.Capabilities,
		rootName: String?,
		hasDataDefinition: Bool
	) -> String? {
		guard capabilities.contains(.staticDiscovery) else { return nil }
		var lines: [String] = []
		if let rootName {
			lines.append(capabilities.contains(.runtimeSelection)
				? "The current \(rootName) document is the implicit root."
				: "The \(rootName) declaration is the implicit root; no live values.")
		}
		if hasDataDefinition {
			if configuration.vocabularyOptions?.aliases == true {
				lines.append("DataDefinition provides primary names and aliases. Use aliases to interpret concepts and primary names as keys.")
			} else {
				lines.append("DataDefinition provides primary names. Use them as keys.")
			}
		} else {
			lines.append("Use declared primary names as keys.")
		}
		return lines.joined(separator: "\n")
	}
}
