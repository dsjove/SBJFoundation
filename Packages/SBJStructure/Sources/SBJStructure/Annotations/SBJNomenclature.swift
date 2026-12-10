import SBJLocalization

/// Contributes nomenclature, discoverable computed properties and supported instance methods from one structural extension.
@attached(member, names: named(_extensionNomenclature), named(propertyNomenclature), named(sbjProperties), named(_extensionMethodNomenclature), named(methodNomenclature), named(sbjMethods))
public macro SBJStructureExtension() = #externalMacro(
    module: "SBJStructureMacros", type: "SBJStructureExtensionMacro"
)

/// Synthesizes enum-case metadata lookup from `caseNameNomenclature` static members
/// on an extension. Case declarations remain free of metadata annotations.
///
/// A distinct extension marker is needed because an extension macro cannot
/// determine whether the extended type is an enum from extension syntax alone.
@attached(member, names: named(sbjCaseNomenclature), named(_extensionMethodNomenclature), named(methodNomenclature), named(sbjMethods))
public macro SBJNomenclatureEnum() = #externalMacro(
    module: "SBJStructureMacros", type: "SBJNomenclatureMacro"
)
