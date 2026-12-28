import SBJLocalization
import SBJHelp
import SBJFileResources

public extension SBJBundledContentReference {
	static var assistantAuditHelp: Self {
		.help("Communication Audit", resourceName: "SBJAssistantAuditHelp", bundle: .module)
	}
}

public extension SBJHelpConfiguration {
	/// Use the same semantic vocabulary as the visible audit, including host
	/// overrides. Help has no effect on model registration or inference.
	static func assistantAuditHelp(vocabulary: SBJAssistantVocabulary = .init()) -> Self {
		var configuration = Self.standard
		configuration.addSymbolSet(SBJAssistantAuditSymbology.self)
		configuration.addNomenclatureSet(SBJAssistantNomenclature.self)
		configuration.nomenclatures.merge(vocabulary.entries) { _, current in current }
		return configuration
	}
}
