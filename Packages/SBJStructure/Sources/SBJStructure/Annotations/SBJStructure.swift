/// Generates structural metadata for structs, enums and final classes, including
/// accessible stored and computed properties and supported instance methods.
/// Codable is independent. Stored-state comparison includes private and excluded state.
/// Content evaluation and structural comparison can be independently omitted.
/// Invariant validation remains available.
/// No storage, property wrappers or accessors are generated.
/// Atomic types retain their full structural definition but are presented as one business value.
@attached(member,
    names:
        // Business
            named(_hasContent), named(hasContent),
            named(_invariant), named(invariant),
            named(_sbjStructuralEquals), named(sbjStructuralEquals),
            named(sbjDefaultValue), named(sbjSwiftInitializerParameters),
            named(sbjSwiftWritablePropertyNames),
            named(sbjCreateDefaultValueIfPossible),
            named(_sbjDeclaredProperties), named(_nomenclature),
            named(_sbjDeclaredPropertyName), named(_sbjDeclaredMethods), named(_sbjDeclaredMethodNomenclature),
            named(sbjHasCompleteStoredDefinition), named(sbjReferencedContentOccurrences),
        // Swift Code Encoder Enum
            named(sbjCaseName),
            named(sbjCaseNames), named(sbjCaseNomenclature), named(sbjAssociatedCases)
)

@attached(extension,
    conformances:
        // Structural type
            SBJMutableStructure,
            SBJDefaultValueCreatable,
        // Swift Code Encoder Enum / payload-enum marker
            SBJEnumCaseIdentifiable, SBJStructuredEnum, SBJStructuralComparable, HasContentCheckable, SBJAtomicStructuralValue)

public macro SBJStructure(
	atomic: Bool = false,
	structuralEquivalence: Bool = true,
	hasContent: Bool = true
) = #externalMacro(
    module: "SBJStructureMacros",
    type: "SBJStructureMacro"
)
