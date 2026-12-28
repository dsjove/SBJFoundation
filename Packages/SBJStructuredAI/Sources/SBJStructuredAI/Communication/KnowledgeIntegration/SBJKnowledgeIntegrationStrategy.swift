import SBJStructuredSemantics

/// Selects static knowledge and teaches its interpretation. It never resolves
/// free-form language, reads an instance, executes a tool or performs inference.
struct SBJKnowledgeIntegrationStrategy {
	let configuration: SBJAIKnowledgeIntegration

	var automatic: Bool { configuration.schema == .automatic }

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
		let shape = definition.options.structural ? "Declared hierarchy, not live data." : "Names and selected meanings, not a hierarchy."
		let completeness = definition.isCatalogTruncated ? " More names may exist." : ""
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
				? "The root is the current \(rootName) document."
				: "The root is the \(rootName) declaration. No live values.")
		}
		if hasDataDefinition {
			if configuration.vocabularyOptions?.aliases == true {
				lines.append("Use DataDefinition aliases to find primary names.")
			}
			lines.append(capabilities.contains(.runtimeSelection)
				? "Include target names from the user in resolve, even when absent from DataDefinition. They may be live member names."
				: "Include target names from the user in resolve, even when absent from DataDefinition. They may be omitted declarations.")
		} else {
			lines.append("Use target names from the user and tools.")
		}
		return lines.joined(separator: "\n")
	}
}
