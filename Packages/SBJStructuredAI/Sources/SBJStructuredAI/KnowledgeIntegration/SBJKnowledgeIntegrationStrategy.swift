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

    func guidance(capabilities: SBJAIInstructions.Capabilities, rootName: String?) -> String? {
        guard capabilities.contains(.staticDiscovery) else { return nil }
        var lines: [String] = []
        if let rootName {
            let scope = capabilities.contains(.runtimeSelection) || capabilities.contains(.runtimeReads)
                ? "The connected Source represents the current \(rootName) document. Its root is implicit; no separate document selection is needed."
                : "The connected Source describes \(rootName) declarations; no live document is implied."
            lines.append(scope)
        }
        lines.append("Combine your inherent domain knowledge with application nomenclature. Use names and aliases to interpret concepts, not to restrict conversation. For tool keys use declared primary names or canonical keys, not invented identifiers. Declared structure wins over inferred relationships; declared nomenclature refines meaning in that structure. Discover missing meaning or relationships when needed. Integrate discovery evidence with what you know into a useful answer; preserve distinctions and uncertainty. Do not read current values merely to explain declared concepts. The User need not name the application or choose the knowledge source.")
        return lines.joined(separator: "\n")
    }
}
