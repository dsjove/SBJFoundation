import Foundation
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// A generation layer augments the structural declarations without changing them.
/// Layers are ordered and may be composed by higher-level macro packages.
/// No editor runtime types are referenced by the structural generator.
public protocol SBJMacroGenerationLayer {
    func additionalConformances(isStruct: Bool, hasEnumPayload: Bool) -> [String]
    func nonStructuralProperty(name: String) -> String?
    func storedProperty(name: String, disclosure: String) -> String?
    func structMembers(access: String, fields: [String]) -> [DeclSyntax]
    func enumMembers(access: String, cases: [SBJStructureGeneration.EnumCaseInfo]) -> [DeclSyntax]
}

public extension SBJMacroGenerationLayer {
    func additionalConformances(isStruct: Bool, hasEnumPayload: Bool) -> [String] { [] }
    func nonStructuralProperty(name: String) -> String? { nil }
    func storedProperty(name: String, disclosure: String) -> String? { nil }
    func structMembers(access: String, fields: [String]) -> [DeclSyntax] { [] }
    func enumMembers(access: String, cases: [SBJStructureGeneration.EnumCaseInfo]) -> [DeclSyntax] { [] }
}

/// Structural generation shared by structural and presentation-aware macros.
public enum SBJStructureGeneration {
    private static func hasBothAnnotations(_ declaration: some DeclGroupSyntax) -> Bool {
        let attributes: AttributeListSyntax
        if let declaration = declaration.as(StructDeclSyntax.self) {
            attributes = declaration.attributes
        } else if let declaration = declaration.as(ClassDeclSyntax.self) {
            attributes = declaration.attributes
        } else if let declaration = declaration.as(EnumDeclSyntax.self) {
            attributes = declaration.attributes
        } else {
            return false
        }
        let names = Set(attributes.compactMap { element -> String? in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription
        })
        return names.contains("SBJStructure") && names.contains("SBJEditable")
    }

    public static func members(
        of declaration: some DeclGroupSyntax,
        in context: some MacroExpansionContext,
        layers: [any SBJMacroGenerationLayer] = [],
        structuralEquivalence: Bool = true,
        hasContent: Bool = true
    ) throws -> [DeclSyntax] {
        if hasBothAnnotations(declaration) {
            throw SBJStructureMacroError.conflictingAnnotations
        }
        if let structDecl = declaration.as(StructDeclSyntax.self) {
            return recordMembers(for: structDecl, rootType: "Self", in: context, layers: layers, structuralEquivalence: structuralEquivalence, hasContent: hasContent)
        }
        if let enumDecl = declaration.as(EnumDeclSyntax.self) {
            return enumMembers(for: enumDecl, in: context, layers: layers, structuralEquivalence: structuralEquivalence, hasContent: hasContent)
        }
        if let classDecl = declaration.as(ClassDeclSyntax.self), layers.isEmpty {
            try validateClass(classDecl)
            return recordMembers(
                for: classDecl,
                rootType: classDecl.name.trimmedDescription,
                in: context,
                layers: layers,
                structuralEquivalence: structuralEquivalence,
                hasContent: hasContent
            )
        }
        throw SBJStructureMacroError.onlyStructsOrEnums
    }

    public static func extensions(
        of declaration: some DeclGroupSyntax,
        type: some TypeSyntaxProtocol,
        layers: [any SBJMacroGenerationLayer] = [],
        structuralEquivalence: Bool = true,
        hasContent: Bool = true
    ) throws -> [ExtensionDeclSyntax] {
        if hasBothAnnotations(declaration) {
            return [] // The member expansion reports the conflict.
        }
        let isStruct = declaration.is(StructDeclSyntax.self)
        let isClass = declaration.is(ClassDeclSyntax.self)
        if let classDecl = declaration.as(ClassDeclSyntax.self), layers.isEmpty {
            try validateClass(classDecl)
        }
        guard isStruct || (isClass && layers.isEmpty) || declaration.is(EnumDeclSyntax.self) else {
            throw SBJStructureMacroError.onlyStructsOrEnums
        }
        let hasPayload = declaration.as(EnumDeclSyntax.self).map { enumCases(in: $0).contains { !$0.parameters.isEmpty } } ?? false
        var conformances = (isStruct || isClass) ? ["SBJMutableStructure"] :
            (hasPayload ? ["SBJEnumCaseIdentifiable", "SBJStructuredEnum", "SBJDefaultValueCreatable"] : ["SBJEnumCaseIdentifiable"])
        if structuralEquivalence { conformances.append("SBJStructuralComparable") }
        if hasContent && (isStruct || isClass || hasPayload) { conformances.append("HasContentCheckable") }
        for layer in layers {
            conformances.append(contentsOf: layer.additionalConformances(isStruct: isStruct, hasEnumPayload: hasPayload))
        }
        let conformance = conformances.map { isolationPrefix(of: declaration) + $0 }.joined(separator: ", ")

        let extensionDecl: DeclSyntax = """
        extension \(type.trimmed): \(raw: conformance) {}
        """
        return [extensionDecl.cast(ExtensionDeclSyntax.self)]
    }

	/// Final classes have a concrete Self for invariant generic requirements.
	private static func validateClass(_ declaration: ClassDeclSyntax) throws {
		guard declaration.modifiers.contains(where: { $0.name.text == "final" }) else {
			throw SBJStructureMacroError.classMustBeFinal
		}
	}

	/// Explicit MainActor works even when the consumer has not enabled isolated
	/// conformance inference. Other global actors and inferred isolation are
	/// resolved by the compiler when that feature is enabled.
	public static func isolationPrefix(of declaration: some DeclGroupSyntax) -> String {
		for element in declaration.attributes {
			guard let name = element.as(AttributeSyntax.self)?.attributeName.trimmedDescription,
				name == "MainActor" || name == "Swift.MainActor" else { continue }
			return "@\(name) "
		}
		return ""
	}

    // MARK: - Records

    private static func recordMembers(
        for structDecl: some DeclGroupSyntax,
        rootType: String,
        in context: some MacroExpansionContext,
        layers: [any SBJMacroGenerationLayer],
        structuralEquivalence: Bool,
        hasContent: Bool
    ) -> [DeclSyntax] {
        
        // Named static declarations (`nameNomenclature`, etc.) provide zero-boilerplate
        // metadata. The underscored implementation remains callable by explicit
        // static propertyNomenclature(for:) overrides, including overrides in extensions.
        let conventionalNomenclatureNames: Set<String> = Set(structDecl.memberBlock.members.compactMap { member in
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
                  let binding = variable.bindings.first,
                  let id = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                  id.hasSuffix("Nomenclature") else { return nil }
            return String(id.dropLast(12))
        })

        let access = effectiveAccessPrefix(modifiers: structDecl.modifiers, in: context)
        let isClass = structDecl.is(ClassDeclSyntax.self)
        let observationTrackedNames = Set(structDecl.memberBlock.members.compactMap { member -> String? in
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  hasAttribute(named: "ObservationTracked", on: variable) else { return nil }
            return variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
        })

        var propertyEntries: [String] = []
        var writableStoredNames: [String] = []
        var stateMembers: [String] = []
        var comparisonMembers: [String] = []
        var hasUninspectableState = structDecl.memberBlock.members.contains { member in
            guard let conditional = member.decl.as(IfConfigDeclSyntax.self) else { return false }
            return containsConditionalStoredState(conditional)
        }
        var hasUninspectableComparisonState = structDecl.memberBlock.members.contains { member in
            guard let conditional = member.decl.as(IfConfigDeclSyntax.self) else { return false }
            return containsConditionalStoredState(conditional, forComparison: true)
        }
        var readableStateMembers: [String] = []
        var storedSemanticMembers: [String] = []
        var semanticNames: [String] = []
        var entries: [String] = []
        var invariantStatements: [String] = []
        let hasExplicitHasContent = structDecl.memberBlock.members.contains { member in
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { return false }
            return variable.bindings.contains { binding in
                binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "hasContent"
            }
        }
        let hasExplicitInvariant = structDecl.memberBlock.members.contains { member in
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return function.name.text == "invariant"
        }
        let hasExplicitStructuralEquals = structDecl.memberBlock.members.contains { member in
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return function.name.text == "sbjStructuralEquals"
        }
        let hasExplicitDefaultValue = structDecl.memberBlock.members.contains { member in
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return function.name.text == "sbjDefaultValue"
        }

        for member in structDecl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            guard !variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class) }) else {
                continue
            }
            for binding in variable.bindings {
                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else {
                    hasUninspectableState = true
                    if !hasAttribute(named: "SBJExcludeFromStructuralEquivalence", on: variable) { hasUninspectableComparisonState = true }
                    continue
                }
                let name = identifier.identifier.text
                if isClass && hasAttribute(named: "ObservationIgnored", on: variable) &&
                    (name == "_observationRegistrar" || (name.hasPrefix("_") && observationTrackedNames.contains(String(name.dropFirst())))) {
                    continue
                }

                let computed = isComputed(binding) && !hasAttribute(named: "ObservationTracked", on: variable)
                if !computed {
                    stateMembers.append(name)
                    if !hasAttribute(named: "SBJExcludeFromStructuralEquivalence", on: variable) { comparisonMembers.append(name) }
                }
                if variable.modifiers.contains(where: { $0.name.text == "lazy" }) {
                    // A lazy getter mutates a value-type receiver and cannot be read by this witness.
                    // Do not silently report equal state; a custom witness can define this contract.
                    hasUninspectableState = true
                    if !hasAttribute(named: "SBJExcludeFromStructuralEquivalence", on: variable) { hasUninspectableComparisonState = true }
                    continue
                }
                if !computed { readableStateMembers.append(name) }
                guard isDiscoverable(variable, binding: binding) else {
                    if !computed, let description = propertyDescription(variable: variable, binding: binding, rootType: rootType, in: context) {
                        invariantStatements += description.invariants
                    }
                    continue
                }
                semanticNames.append(name)
                let writable = isWritable(variable, binding: binding)
                if !computed { storedSemanticMembers.append(name) }

                guard let description = propertyDescription(variable: variable, binding: binding, rootType: rootType, in: context) else { continue }
                propertyEntries.append(description.entry)

                if writable && !computed {
                    writableStoredNames.append(name)
                }

                // Writable presentation eligibility is distinct from structural metadata.
                if (fieldIsExcluded(on: variable) || hasAttribute(named: "SBJEditorExclude", on: variable)) { continue }

                // Read-only properties remain in the definition but cannot produce an editing field.
                if !writable { continue }

                for layer in layers {
                    if let field = layer.storedProperty(name: name, disclosure: editorDisclosure(on: variable) ?? ".closed") {
                        entries.append(field)
                    }
                }
            }
        }

        if hasUninspectableState {
            context.diagnose(Diagnostic(node: structDecl.as(StructDeclSyntax.self).map { Syntax($0.name) } ?? Syntax(structDecl), message: UninspectableStateDiagnostic()))
        }
        let hasExplicitGeneratedInfo = structDecl.memberBlock.members.contains { member in
            guard let method = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return method.name.text == "_nomenclature"
        }
        let conventionalEntries = semanticNames.filter { conventionalNomenclatureNames.contains($0) }

        let propertyBody = propertyEntries.joined(separator: ",\n")
        let writableStoredBody = writableStoredNames.map { swiftStringLiteral($0) }.joined(separator: ", ")
        var result: [DeclSyntax] = []
        if !hasExplicitGeneratedInfo {
            let generatedCases = conventionalEntries.map { name in
                "if keyPath == \\\(rootType).\(name) { return Self.\(name)Nomenclature }"
            }.joined(separator: "\n                ")
            result.append(DeclSyntax(stringLiteral: """
            \(access)static func _nomenclature<Value>(for keyPath: KeyPath<\(rootType), Value>) -> SBJNomenclature? {
                \(generatedCases)
                return nil
            }
            """))
        }
        result += [
            DeclSyntax(stringLiteral: """
            \(access)static var sbjSwiftWritablePropertyNames: Set<String> {
                [\(writableStoredBody)]
            }
            """),
            DeclSyntax(stringLiteral: """
            \(access)static var _sbjDeclaredProperties: [SBJPropertyMetadata<\(rootType)>] {
                [
                    \(propertyBody)
                ]
            }
            """),
        ]
        let sourceNameCases = semanticNames.map { name in
            "if keyPath == \\\(rootType).\(name) { return \(swiftStringLiteral(name)) }"
        }.joined(separator: "\n")
        result.append(DeclSyntax(stringLiteral: """
            \(access)static func _sbjDeclaredPropertyName(for keyPath: PartialKeyPath<\(rootType)>) -> String? {
                \(sourceNameCases)
                return nil
            }
            """))
        result.append(contentsOf: SBJMethodGeneration.declaredMembers(of: structDecl, access: access, rootType: rootType))
        for layer in layers {
            result.append(contentsOf: layer.structMembers(access: access, fields: entries))
        }

        if hasContent {
            let contentExpression = "\(rootType).sbjProperties.contains { !$0.isPresentationExcluded && SBJContentCheck.hasContent($0.value(in: self)) }"
            result.append(
                DeclSyntax(stringLiteral: """
                \(access)var _hasContent: Bool {
                    \(isClass ? "SBJReferenceTraversal.visit(self, operation: .content, onCycle: false) { \(contentExpression) }" : contentExpression)
                }
                """)
            )

            if !hasExplicitHasContent {
                result.append(
                    DeclSyntax(stringLiteral: """
                    \(access)var hasContent: Bool {
                        _hasContent
                    }
                    """)
                )
            }

        }

        let invariantBody = (invariantStatements + ["for property in \(rootType).sbjProperties { try property.validate(in: self, at: keyPath) }"]).joined(separator: "\n")
        result.append(
            DeclSyntax(stringLiteral: """
            \(access)func _invariant(at keyPath: SBJValidationKeyPath) throws {
                \(isClass ? "try SBJReferenceTraversal.visit(self, operation: .validation, onCycle: ()) { \(invariantBody) }" : invariantBody)
            }
            """)
        )
        if !hasExplicitInvariant {
            result.append(
                DeclSyntax(stringLiteral: """
                \(access)func invariant(at keyPath: SBJValidationKeyPath) throws {
                    try _invariant(at: keyPath)
                }
                """)
            )
        }

        if structuralEquivalence {
            let structuralExpression = hasUninspectableComparisonState ? "false" : comparisonMembers.isEmpty
                ? "true"
                : comparisonMembers.map { "SBJStructuralCompare.equals(self.\($0), other.\($0))" }.joined(separator: " &&\n")
            result.append(
                DeclSyntax(stringLiteral: """
                \(access)func _sbjStructuralEquals(_ other: \(rootType)) -> Bool {
                    \(isClass ? "SBJReferenceTraversal.compare(self, other) { \(structuralExpression) }" : structuralExpression)
                }
                """)
            )
            if !hasExplicitStructuralEquals {
                result.append(
                    DeclSyntax(stringLiteral: """
                    \(access)func sbjStructuralEquals(_ other: \(rootType)) -> Bool {
                        _sbjStructuralEquals(other)
                    }
                    """)
                )
            }

        }

        if !structDecl.memberBlock.members.contains(where: { $0.decl.as(FunctionDeclSyntax.self)?.name.text == "sbjReferencedContentOccurrences" }) {
            let resourceBody = readableStateMembers.map { name in
                "SBJReferencedContentTraversal.occurrences(in: self.\(name), path: SBJReferencedContentTraversal.appending(\(swiftStringLiteral(name)), to: path))"
            }.joined(separator: " + ")
            result.append(DeclSyntax(stringLiteral: """
                \(access)func sbjReferencedContentOccurrences(path: String) -> [SBJReferencedContentOccurrence] {
                    \(isClass ? "SBJReferenceTraversal.visit(self, operation: .resources, onCycle: []) { \(resourceBody.isEmpty ? "[]" : resourceBody) }" : resourceBody.isEmpty ? "[]" : resourceBody)
                }
                """))
        }
        result.append(DeclSyntax(stringLiteral: """
            \(access)static var sbjHasCompleteStoredDefinition: Bool { \(!hasUninspectableState && stateMembers == storedSemanticMembers) }
            """))

        // Source-export selection is independent of default construction. An explicit
        // @SBJDesignatedInit remains the override when multiple complete signatures exist.
        if let inferred = inferredSwiftInitializerParameters(for: structDecl, properties: storedSemanticMembers, access: access, context: context) {
            result.append(DeclSyntax(stringLiteral: inferred))
        }

        if !hasExplicitDefaultValue {
            if canInitializeWithoutArguments(structDecl) {
                result.append(
                    DeclSyntax(stringLiteral: """
                    \(access)static func sbjDefaultValue() -> Self? {
                        .init()
                    }
                    """)
                )
            } else if let generated = designatedDefaultFactory(for: structDecl, access: access) {
                result.append(DeclSyntax(stringLiteral: generated))
            }
        }

        return result
    }

    /// Infer export metadata only when exactly one initializer covers all coded
    /// stored properties by internal or external parameter names. Do not guess
    /// when overloaded signatures are equally complete.
    private static func inferredSwiftInitializerParameters(
        for declaration: some DeclGroupSyntax,
        properties: [String],
        access: String,
        context: some MacroExpansionContext
    ) -> String? {
        let initializers = declaration.memberBlock.members.compactMap { $0.decl.as(InitializerDeclSyntax.self) }
        // A peer macro on the designated initializer already emits this member.
        if initializers.contains(where: { initializer in
            initializer.attributes.contains(where: { element in
                element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "SBJDesignatedInit"
            })
        }) { return nil }
        let names = Set(properties)
        // A reconstruction initializer must accept the stored property's type,
        // not merely reuse its name. Convenience overloads often transform
        // strings into richer values or accept generic presentation inputs.
        let propertyTypes: [String: String] = Dictionary(uniqueKeysWithValues:
            declaration.memberBlock.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }
                .flatMap { variable in
                    variable.bindings.compactMap { binding -> (String, String)? in
                        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                              names.contains(name), let type = binding.typeAnnotation?.type else { return nil }
                        return (name, type.trimmedDescription.replacingOccurrences(of: " ", with: ""))
                    }
                }
        )
        let candidates = initializers.compactMap { initializer -> [String]? in
            guard initializer.optionalMark == nil,
                  initializer.signature.effectSpecifiers == nil,
                  initializer.genericParameterClause == nil else { return nil }
            let parameters = initializer.signature.parameterClause.parameters
            guard parameters.count == properties.count else { return nil }
            var matched = Set<String>()
            var result: [String] = []
            for parameter in parameters {
                let external = parameter.firstName.text
                let internalName = parameter.secondName?.text ?? external
                let property: String
                if names.contains(internalName) { property = internalName }
                else if external != "_" && names.contains(external) { property = external }
                else { return nil }
                // Without a type match, parameter-name coincidence is not
                // sufficient to reconstruct the stored value. Inference is
                // conservative; complex conversions require designation.
                guard let storedType = propertyTypes[property] else { return nil }
                let parameterType = parameter.type.trimmedDescription.replacingOccurrences(of: " ", with: "")
                // A stored T can be passed to an initializer accepting T?.
                // This supports default-substituting initializers (e.g. PageLayout
                // margins) without admitting unrelated convenience overloads.
                let isDirectType = parameterType == storedType
                let isOptionalInput = parameter.type.as(OptionalTypeSyntax.self).map {
                    $0.wrappedType.trimmedDescription.replacingOccurrences(of: " ", with: "") == storedType
                } ?? false
                guard (isDirectType || isOptionalInput),
                      matched.insert(property).inserted else { return nil }
                let label = external == "_" ? "nil" : swiftStringLiteral(external)
                let defaultArg = parameter.defaultValue.map {
                    ", defaultExpression: " + swiftStringLiteral($0.value.trimmedDescription)
                } ?? ""
                result.append(".init(propertyName: \(swiftStringLiteral(property)), label: \(label)\(defaultArg))")
            }
            return matched == names ? result : nil
        }
        if candidates.count > 1 {
            context.diagnose(Diagnostic(
                node: declaration.as(StructDeclSyntax.self).map { Syntax($0.name) } ?? Syntax(declaration),
                message: AmbiguousReconstructionInitializerDiagnostic(count: candidates.count)
            ))
        }
        // With explicit initializers, never pretend Swift's memberwise initializer
        // exists. An empty mapping requests a Codable reconstruction fallback.
        if (!initializers.isEmpty || declaration.is(ClassDeclSyntax.self)) && candidates.count != 1 {
            return """
            \(access)static var sbjSwiftInitializerParameters: [SBJSwiftInitializerParameter] { [] }
            """
        }
        guard candidates.count == 1, let parameters = candidates.first else { return nil }
        return """
        \(access)static var sbjSwiftInitializerParameters: [SBJSwiftInitializerParameter] {
            [\(parameters.joined(separator: ",\n"))]
        }
        """
    }

    /// Synthesize a context-free factory from the source-level designated initializer.
    /// Defaulted arguments are intentionally omitted: Swift evaluates their declared
    /// defaults, while required arguments are resolved through SBJDefaultValue.
    private static func designatedDefaultFactory(for structDecl: some DeclGroupSyntax, access: String) -> String? {
        let designated = structDecl.memberBlock.members.compactMap {
            $0.decl.as(InitializerDeclSyntax.self)
        }.filter { initializer in
            initializer.attributes.contains { element in
                guard case .attribute(let attribute) = element else { return false }
                return attribute.attributeName.trimmedDescription == "SBJDesignatedInit"
            }
        }
        guard designated.count == 1, let initializer = designated.first else { return nil }
        let signature = initializer.signature.trimmedDescription
        guard !signature.contains("async"), !signature.contains("throws"),
              !signature.contains("rethrows"), initializer.optionalMark == nil else { return nil }

        var declarations: [String] = []
        var arguments: [String] = []
        for (index, parameter) in initializer.signature.parameterClause.parameters.enumerated() {
            if parameter.defaultValue != nil { continue }
            let type = parameter.type.trimmedDescription
            // Inout, variadic and function arguments are not safely constructible
            // through the context-free factory.
            if type.hasPrefix("inout ") || parameter.ellipsis != nil { return nil }
            let local = "sbjArg\(index)"
            declarations.append("guard let \(local): \(type) = SBJDefaultValue.value(for: \(type).self) else { return nil }")
            let external = parameter.firstName.text
            arguments.append(external == "_" ? local : "\(external): \(local)")
        }
        let body = (declarations + ["return .init(\(arguments.joined(separator: ", ")))"]).joined(separator: "\n")
        return """
        \(access)static func sbjDefaultValue() -> Self? {
            \(body)
        }
        """
    }

    private static func canInitializeWithoutArguments(_ structDecl: some DeclGroupSyntax) -> Bool {
        let initializers = structDecl.memberBlock.members.compactMap {
            $0.decl.as(InitializerDeclSyntax.self)
        }

        if !initializers.isEmpty {
			let candidates = initializers.filter { initializer in
				initializer.optionalMark == nil &&
				initializer.signature.effectSpecifiers == nil &&
				initializer.genericParameterClause == nil &&
				initializer.signature.parameterClause.parameters.allSatisfy { $0.defaultValue != nil }
			}
			// An explicit init() wins over overloads with omitted defaults.
			return candidates.contains { $0.signature.parameterClause.parameters.isEmpty } || candidates.count == 1
        }

		// A class may inherit a superclass initializer. Syntax alone cannot
		// distinguish a superclass from protocol conformances; an explicit
		// initializer or explicit sbjDefaultValue resolves that case.
		if let classDecl = structDecl.as(ClassDeclSyntax.self), classDecl.inheritanceClause != nil {
			return false
		}

        // With no explicit initializer, Swift synthesizes `init()` when every
        // stored instance property has an initializer. Computed/static members
        // do not participate.
        for member in structDecl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            if variable.modifiers.contains(where: {
                $0.name.tokenKind == .keyword(.static) || $0.name.tokenKind == .keyword(.class)
            }) { continue }

            for binding in variable.bindings {
                guard !isComputed(binding) || hasAttribute(named: "ObservationTracked", on: variable) else { continue }
                if binding.initializer != nil { continue }

                // Stored Optional properties are implicitly initialized to nil,
                // even when there is no explicit `= nil` initializer.
                if binding.typeAnnotation?.type.as(OptionalTypeSyntax.self) != nil {
                    continue
                }

                return false
            }
        }
        return true
    }

    // MARK: - Associated-value enums

    public struct EnumParameter {
        public let type: String
        public let fieldNameExpression: String
        public let constructorLabel: String?
        public let variableName: String
        public let defaultExpression: String?
    }

    public struct EnumCaseInfo {
        public let caseName: String
        public let displayNameExpression: String
        public let parameters: [EnumParameter]
    }

    private static func enumMembers(
        for enumDecl: EnumDeclSyntax,
        in context: some MacroExpansionContext,
        layers: [any SBJMacroGenerationLayer],
        structuralEquivalence: Bool,
        hasContent: Bool
    ) -> [DeclSyntax] {
        let access = effectiveAccessPrefix(modifiers: enumDecl.modifiers, in: context)
        let cases = enumCases(in: enumDecl)
        let hasExplicitStructuralEquals = enumDecl.memberBlock.members.contains { member in
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return function.name.text == "sbjStructuralEquals"
        }

        let hasPayload = cases.contains { !$0.parameters.isEmpty }
        let failableCreatorBody = enumFailableCreatorBody(for: cases)
        let sourceCaseNames = cases.map { swiftStringLiteral($0.caseName) }.joined(separator: ", ")
        let sourceCaseNameSwitch = cases.map { info in
            "case \(casePattern(info)): \(swiftStringLiteral(info.caseName))"
        }.joined(separator: "\n        ")

        // Case presentation names come from `caseNameNomenclature` members in a metadata
        // extension. The protocol's default lookup returns nil when none exists.
        // Metadata may also live beside the enum's cases as conventional
        // `static let caseNameNomenclature` members. Extension metadata is synthesized
        // independently by @SBJNomenclatureEnum.
        let nomenclatureNames = Set(enumDecl.memberBlock.members.compactMap { member -> String? in
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }),
                  let id = variable.bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                  id.hasSuffix("Nomenclature") else { return nil }
            return String(id.dropLast(12))
        })
        let namedCaseInfo = cases.filter { nomenclatureNames.contains($0.caseName) }
        let infoSwitch = namedCaseInfo.map { info in
            "case \(swiftStringLiteral(info.caseName)): return Self.\(info.caseName)Nomenclature"
        }.joined(separator: "\n            ")

        var result: [DeclSyntax] = [
            DeclSyntax(stringLiteral: """
            public static var sbjCaseNames: [String] {
                [\(sourceCaseNames)]
            }
            """),
            DeclSyntax(stringLiteral: """
            public var sbjCaseName: String {
                switch self {
                \(sourceCaseNameSwitch)
                }
            }
            """),
        ]

        if !namedCaseInfo.isEmpty {
            result.append(DeclSyntax(stringLiteral: """
            public static func sbjCaseNomenclature(for caseName: String) -> SBJNomenclature? {
                switch caseName {
                \(infoSwitch)
                default: return nil
                }
            }
            """))
        }

        result.append(contentsOf: SBJMethodGeneration.declaredMembers(of: enumDecl, access: access))

        // Plain enums supply exact case names for source export but use the
        // generic CaseIterable & Hashable editor, without associated-value APIs.
        guard hasPayload else {
            if structuralEquivalence && !hasExplicitStructuralEquals {
                result.append(DeclSyntax(stringLiteral: """
                    \(access)func sbjStructuralEquals(_ other: Self) -> Bool { sbjCaseName == other.sbjCaseName }
                    """))
            }
            return result
        }

        let associatedCases = cases.map { info in
            let pattern = casePattern(info)
            let creator = enumOptionalCreatorBody(for: info)
            let payloads = info.parameters.enumerated().map { index, parameter in
                let names = info.parameters.indices.map { $0 == index ? info.parameters[$0].variableName : "_" }
                let getPattern = caseLetPattern(info, names: names)
                let otherNames = info.parameters.indices.map { $0 == index ? "_" : info.parameters[$0].variableName }
                let setPattern = caseLetPattern(info, names: otherNames)
                let caseKeyword = otherNames.contains(where: { $0 != "_" }) ? "case let" : "case"
                var replacement = info.parameters.map(\.variableName)
                replacement[index] = "newValue"
                let constructed = caseConstruction(info, values: replacement)
                return """
                SBJAssociatedValue<Self>(
                    name: \(parameter.fieldNameExpression),
                    constructorLabel: \(parameter.constructorLabel.map(swiftStringLiteral) ?? "nil"),
                    get: { root in
                        guard case let \(getPattern) = root else {
                            preconditionFailure("Associated value accessed for the wrong enum case")
                        }
                        return \(parameter.variableName)
                    },
                    set: { root, newValue in
                        guard \(caseKeyword) \(setPattern) = root else { return }
                        root = \(constructed)
                    }
                )
                """
            }.joined(separator: ",\n")
            return """
            SBJAssociatedCase<Self>(
                sourceName: \(swiftStringLiteral(info.caseName)),
                matches: { value in
                    if case \(pattern) = value { return true }
                    return false
                },
                makeDefault: {
                    \(creator)
                },
                associatedValues: [
                    \(payloads)
                ]
            )
            """
        }.joined(separator: ",\n")
        result.append(DeclSyntax(stringLiteral: """
            \(access)static var sbjAssociatedCases: [SBJAssociatedCase<Self>] {
                [
                    \(associatedCases)
                ]
            }
            """))
        for layer in layers {
            result.append(contentsOf: layer.enumMembers(access: access, cases: cases))
        }
        result.append(DeclSyntax(stringLiteral: """
            \(access)static func sbjCreateDefaultValueIfPossible() -> Self? {
                \(failableCreatorBody)
            }
            """))

        if hasContent && !enumDecl.memberBlock.members.contains(where: { member in
            member.decl.as(VariableDeclSyntax.self)?.bindings.contains {
                $0.pattern.as(IdentifierPatternSyntax.self)?.identifier.text == "hasContent"
            } == true
        }) {
            result.append(DeclSyntax(stringLiteral: """
            \(access)var hasContent: Bool {
                let children = sbjActiveAssociatedChildren()
                return children.isEmpty || children.contains { SBJContentCheck.hasContent($0.value) }
            }
            """))
        }

        if structuralEquivalence {
            let structuralCases = cases.map(enumStructuralComparisonCase).joined(separator: "\n        ")
            result.append(
                DeclSyntax(stringLiteral: """
                \(access)func _sbjStructuralEquals(_ other: Self) -> Bool {
                    switch (self, other) {
                    \(structuralCases)
                    default: return false
                    }
                }
                """)
            )
            if !hasExplicitStructuralEquals {
                result.append(
                    DeclSyntax(stringLiteral: """
                    \(access)func sbjStructuralEquals(_ other: Self) -> Bool {
                        _sbjStructuralEquals(other)
                    }
                    """)
                )
            }
        }

        return result
    }

    private static func enumCases(in declaration: EnumDeclSyntax) -> [EnumCaseInfo] {
        var result: [EnumCaseInfo] = []
        for member in declaration.memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let caseName = element.name.text
                let parametersSyntax = element.parameterClause.map { Array($0.parameters) } ?? []
                let count = parametersSyntax.count
                let parameters = parametersSyntax.enumerated().map { offset, parameter in
                    let firstName = parameter.firstName?.text
                    let secondName = parameter.secondName?.text
                    let constructorLabel: String?
                    if let firstName, firstName != "_" {
                        constructorLabel = firstName
                    } else {
                        constructorLabel = nil
                    }

                    let semanticName: String?
                    if let secondName, secondName != "_" {
                        semanticName = secondName
                    } else if let firstName, firstName != "_" {
                        semanticName = firstName
                    } else {
                        semanticName = nil
                    }

                    let fieldNameExpression: String
                    if let semanticName {
                        fieldNameExpression = "\"\(semanticName)\".uncamelCased"
                    } else if count == 1 {
                        fieldNameExpression = "\"Value\""
                    } else {
                        fieldNameExpression = "\"Value \(offset + 1)\""
                    }

                    return EnumParameter(
                        type: parameter.type.trimmedDescription,
                        fieldNameExpression: fieldNameExpression,
                        constructorLabel: constructorLabel,
                        variableName: "_sbjValue\(offset)",
                        defaultExpression: parameter.defaultValue?.value.trimmedDescription
                    )
                }
                result.append(
                    EnumCaseInfo(
                        caseName: caseName,
                        displayNameExpression: "\"\(caseName)\".uncamelCased",
                        parameters: parameters
                    )
                )
            }
        }
        return result
    }

    public static func enumOptionalCreatorBody(for info: EnumCaseInfo) -> String {
        guard !info.parameters.isEmpty else { return "return Self.\(info.caseName)" }
        let guards = info.parameters.map { parameter in
            if let expression = parameter.defaultExpression {
                return "let \(parameter.variableName): \(parameter.type) = \(expression)"
            }
            return "guard let \(parameter.variableName) = SBJDefaultValue.value(for: \(parameter.type).self) else { return nil }"
        }.joined(separator: "\n                ")
        return """
        \(guards)
                return \(caseConstruction(info, values: info.parameters.map(\.variableName)))
        """
    }

    private static func enumFailableCreatorBody(for cases: [EnumCaseInfo]) -> String {
        guard !cases.isEmpty else { return "return nil" }
        let attempts = cases.map { info in
            let caseBody = enumOptionalCreatorBody(for: info)
            return """
            if let value: Self = ({ () -> Self? in
                \(caseBody)
            })() {
                return value
            }
            """
        }.joined(separator: "\n        ")
        return """
        \(attempts)
        return nil
        """
    }

    private static func enumStructuralComparisonCase(_ info: EnumCaseInfo) -> String {
        guard !info.parameters.isEmpty else {
            return "case (.\(info.caseName), .\(info.caseName)): return true"
        }
        let lhsNames = info.parameters.indices.map { "_sbjLhs\($0)" }
        let rhsNames = info.parameters.indices.map { "_sbjRhs\($0)" }
        let lhsPattern = caseLetPattern(info, names: lhsNames)
        let rhsPattern = caseLetPattern(info, names: rhsNames)
        let comparisons = zip(lhsNames, rhsNames).map {
            "SBJStructuralCompare.equals(\($0), \($1))"
        }.joined(separator: " && ")
        return "case let (\(lhsPattern), \(rhsPattern)): return \(comparisons)"
    }

    public static func casePattern(_ info: EnumCaseInfo) -> String {
        guard !info.parameters.isEmpty else { return ".\(info.caseName)" }
        return ".\(info.caseName)(\(Array(repeating: "_", count: info.parameters.count).joined(separator: ", ")))"
    }

    public static func caseLetPattern(_ info: EnumCaseInfo, names: [String]) -> String {
        guard !names.isEmpty else { return ".\(info.caseName)" }
        return ".\(info.caseName)(\(names.joined(separator: ", ")))"
    }

    public static func caseConstruction(_ info: EnumCaseInfo, values: [String]) -> String {
        guard !values.isEmpty else { return ".\(info.caseName)" }
        let arguments = zip(info.parameters, values).map { parameter, value in
            if let label = parameter.constructorLabel {
                return "\(label): \(value)"
            }
            return value
        }.joined(separator: ", ")
        return ".\(info.caseName)(\(arguments))"
    }

    // MARK: - Shared metadata helpers

    private static func effectiveAccessPrefix(
        modifiers: DeclModifierListSyntax,
        in context: some MacroExpansionContext
    ) -> String {
        for modifier in modifiers {
            switch modifier.name.tokenKind {
            case .keyword(.public), .keyword(.open):
                return "public "
            case .keyword(.private), .keyword(.fileprivate), .keyword(.internal), .keyword(.package):
                return ""
            default:
                continue
            }
        }

        for syntax in context.lexicalContext {
            guard let extensionDecl = syntax.as(ExtensionDeclSyntax.self) else { continue }
            if extensionDecl.modifiers.contains(where: { modifier in
                modifier.name.tokenKind == .keyword(.public) ||
                modifier.name.tokenKind == .keyword(.open)
            }) {
                return "public "
            }
        }

        return ""
    }



    private static func fieldPresentations(on variable: VariableDeclSyntax) -> [(autoExpand: String, exclude: String)] {
        var result: [(autoExpand: String, exclude: String)] = []
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJFieldPresentation" else { continue }
            var values = ["autoExpand": "false", "exclude": "false"]
            if let arguments = attribute.arguments, case .argumentList(let list) = arguments {
                for argument in list {
                    guard let label = argument.label?.text, values[label] != nil else { continue }
                    values[label] = argument.expression.trimmedDescription
                }
            }
            result.append((values["autoExpand"]!, values["exclude"]!))
        }
        return result
    }

    private static func fieldPresentation(on variable: VariableDeclSyntax) -> (autoExpand: String, exclude: String)? {
        fieldPresentations(on: variable).first
    }

    private static func editorDisclosure(on variable: VariableDeclSyntax) -> String? {
        guard let presentation = fieldPresentation(on: variable) else { return nil }
        return presentation.autoExpand == "true" ? ".autoOpen" : ".closed"
    }

    private static func fieldIsExcluded(on variable: VariableDeclSyntax) -> Bool {
        fieldPresentation(on: variable)?.exclude == "true"
    }

    private static func fieldDisplayName(on variable: VariableDeclSyntax, fallback name: String) -> String {
        "\"\(name)\".uncamelCased"
    }

    private static func hasAnnotation(_ name: String, on variable: VariableDeclSyntax) -> Bool {
        variable.attributes.contains { element in
            guard case .attribute(let attribute) = element else { return false }
            return attribute.attributeName.trimmedDescription == name
        }
    }

    private static func textStyle(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard (attribute.attributeName.trimmedDescription == "SBJStringPresentation" || attribute.attributeName.trimmedDescription == "SBJEditorString") else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments,
                  let argument = arguments.first else {
                return nil
            }

            switch argument.expression.trimmedDescription {
            case ".multiline", "SBJStringStyle.multiline":
                return ".multiline"
            case ".singleLine", "SBJStringStyle.singleLine":
                return ".singleLine"
            case ".sheetEdit", "SBJStringStyle.sheetEdit":
                return ".sheetEdit"
            default:
                return nil
            }
        }
        return nil
    }


    private static func textInputOptions(on variable: VariableDeclSyntax) -> (autocorrect: String?, capitalization: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard (attribute.attributeName.trimmedDescription == "SBJStringPresentation" || attribute.attributeName.trimmedDescription == "SBJEditorString") else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return (nil, nil) }

            var autocorrect: String?
            var capitalization: String?
            for argument in arguments {
                switch argument.label?.text {
                case "autocorrect": autocorrect = argument.expression.trimmedDescription
                case "capitalization": capitalization = argument.expression.trimmedDescription
                default: break
                }
            }
            return (autocorrect, capitalization)
        }
        return (nil, nil)
    }


    private static func editorTextConstraints(on variable: VariableDeclSyntax) -> (minLength: String?, maxLength: String?, trimming: String?, allowedValues: String?, pattern: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJString" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return (nil, nil, nil, nil, nil) }
            var minLength: String?
            var maxLength: String?
            var trimming: String?
            var allowedValues: String?
            var pattern: String?
            for argument in arguments {
                switch argument.label?.text {
                case "minLength": minLength = argument.expression.trimmedDescription
                case "maxLength": maxLength = argument.expression.trimmedDescription
                case "trimming": trimming = argument.expression.trimmedDescription
                case "allowedValues": allowedValues = argument.expression.trimmedDescription
                case "pattern": pattern = argument.expression.trimmedDescription
                default: break
                }
            }
            return (minLength, maxLength, trimming, allowedValues, pattern)
        }
        return (nil, nil, nil, nil, nil)
    }

    private static func editorNumberConstraints(on variable: VariableDeclSyntax) -> (range: String?, min: String?, max: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJNumber" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, nil)
            }
            for argument in arguments where argument.label?.text == "range" {
                return (argument.expression.trimmedDescription, nil, nil)
            }
            let minimum = arguments.first { $0.label?.text == "min" }?.expression.trimmedDescription
            let maximum = arguments.first { $0.label?.text == "max" }?.expression.trimmedDescription
            return (nil, minimum, maximum)
        }
        return (nil, nil, nil)
    }

    private static func unitValueMutable(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJUnitValue" else { continue }
            guard let raw = attribute.arguments,
                  case .argumentList(let arguments) = raw else { return "true" }
            return arguments.first(where: { $0.label?.text == "unitMutable" })?.expression.trimmedDescription ?? "true"
        }
        return nil
    }

    private static func unitValueDefault(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJUnitValue",
                  let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { continue }
            return arguments.first(where: { $0.label?.text == "defaultUnit" })?.expression.trimmedDescription
        }
        return nil
    }

    private static func unitValueRequired(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJUnitValue",
                  let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { continue }
            return arguments.first(where: { $0.label?.text == "unit" })?.expression.trimmedDescription
        }
        return nil
    }

    private static func unitValueSystem(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJUnitValue",
                  let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { continue }
            return arguments.first(where: { $0.label?.text == "unitSystem" })?.expression.trimmedDescription
        }
        return nil
    }

    private static func unitValueMinimum(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJUnitValue" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return nil }
            return arguments.first(where: { $0.label?.text == "min" })?.expression.trimmedDescription
        }
        return nil
    }

    private static func editorOptionalRequired(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJOptional" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return "true" }
            for argument in arguments where argument.label?.text == "required" {
                return argument.expression.trimmedDescription
            }
            return "true"
        }
        return nil
    }

    private static func editorIntegerConstraints(on variable: VariableDeclSyntax) -> (range: String?, min: String?, max: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJInteger" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, nil)
            }
            for argument in arguments where argument.label?.text == "range" {
                return (argument.expression.trimmedDescription, nil, nil)
            }
            let minimum = arguments.first { $0.label?.text == "min" }?.expression.trimmedDescription
            let maximum = arguments.first { $0.label?.text == "max" }?.expression.trimmedDescription
            return (nil, minimum, maximum)
        }
        return (nil, nil, nil)
    }

    private static func swiftStringLiteral(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\t", with: "\\t")
        return "\"\(escaped)\""
    }

    private static func elementName(on variable: VariableDeclSyntax, annotation: String) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == annotation,
                  let raw = attribute.arguments,
                  case .argumentList(let args) = raw,
                  let argument = args.first(where: { $0.label?.text == "elementName" }) else { continue }
            let expression = argument.expression.trimmedDescription
            return expression == "nil" ? nil : expression
        }
        return nil
    }

    private static func dictionaryPresentationOptions(
        on variable: VariableDeclSyntax
    ) -> (key: String, value: String, insertable: String, removable: String, sort: String, sortBy: String) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJDictionaryPresentation" else { continue }
            var key = "nil"
            var value = "nil"
            var insertable = "true"
            var removable = "true"
            var sort = "nil"
            var sortBy = ".key"
            if let arguments = attribute.arguments, case .argumentList(let list) = arguments {
                for argument in list {
                    switch argument.label?.text {
                    case "key": key = argument.expression.trimmedDescription
                    case "value": value = argument.expression.trimmedDescription
                    case "insertable": insertable = argument.expression.trimmedDescription
                    case "removable": removable = argument.expression.trimmedDescription
                    case "sort": sort = argument.expression.trimmedDescription
                    case "sortBy": sortBy = argument.expression.trimmedDescription
                    default: break
                    }
                }
            }
            return (key, value, insertable, removable, sort, sortBy)
        }
        return ("nil", "nil", "true", "true", "nil", ".key")
    }

    private static func collectionPresentationOption(_ name: String, annotation: String = "SBJArrayPresentation", on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == annotation else { continue }
            guard let arguments = attribute.arguments,
                  case .argumentList(let list) = arguments else { return "true" }
            for argument in list where argument.label?.text == name {
                return argument.expression.trimmedDescription
            }
            return "true"
        }
        return nil
    }

    private static func arrayOptions(on variable: VariableDeclSyntax) -> (title: String?, minCount: String?, maxCount: String?, unique: String?, uniqueBy: String?, sorted: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJArray" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, nil, "false", nil, nil)
            }

            var title: String?
            var minCount: String?
            var maxCount: String?
            var unique: String? = "false"
            var uniqueBy: String?
            var sorted: String?
            for argument in arguments {
                switch argument.label?.text {
                case "title":
                    let expression = argument.expression.trimmedDescription
                    title = expression == "nil" ? nil : keyPathPropertyName(from: expression)
                case "minCount": minCount = argument.expression.trimmedDescription
                case "maxCount": maxCount = argument.expression.trimmedDescription
                case "unique": unique = argument.expression.trimmedDescription
                case "sorted":
                    let expression = argument.expression.trimmedDescription
                    sorted = expression == "nil" ? nil : expression
                case "uniqueBy":
                    let expression = argument.expression.trimmedDescription
                    uniqueBy = expression == "nil" ? nil : expression
                default:
                    continue
                }
            }
            return (title, minCount, maxCount, unique, uniqueBy, sorted)
        }
        return (nil, nil, nil, nil, nil, nil)
    }

    private static func setOptions(on variable: VariableDeclSyntax) -> (title: String?, minCount: String?, maxCount: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJSet" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, nil)
            }
            var title: String?
            var minCount: String?
            var maxCount: String?
            for argument in arguments {
                switch argument.label?.text {
                case "title":
                    let expression = argument.expression.trimmedDescription
                    title = expression == "nil" ? nil : keyPathPropertyName(from: expression)
                case "minCount": minCount = argument.expression.trimmedDescription
                case "maxCount": maxCount = argument.expression.trimmedDescription
                default: continue
                }
            }
            return (title, minCount, maxCount)
        }
        return (nil, nil, nil)
    }

    private static func dictionaryMemberRuleMetadata(_ expression: String) -> String? {
        let mapping: [(String, String)] = [
            ("SBJStringRules", "string"), ("SBJIntegerRules", "integer"),
            ("SBJNumberRules", "number"), ("SBJUUIDRules", "uuid"),
            ("SBJURLRules", "url"), ("SBJDateRules", "date"),
            ("SBJDataRules", "data")
        ]
        for (type, name) in mapping where expression.hasPrefix(type + "(") {
            return ".\(name)(\(expression))"
        }
        return nil
    }

    private static func dictionaryOptions(on variable: VariableDeclSyntax) -> (minCount: String?, maxCount: String?, key: [String], value: [String]) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJDictionary" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, [], [])
            }
            var minCount: String?
            var maxCount: String?
            var key: [String] = []
            var value: [String] = []
            for argument in arguments {
                switch argument.label?.text {
                case "minCount": minCount = argument.expression.trimmedDescription
                case "maxCount": maxCount = argument.expression.trimmedDescription
                case "key":
                    if let array = argument.expression.as(ArrayExprSyntax.self) {
                        key = array.elements.map { $0.expression.trimmedDescription }
                    }
                case "value":
                    if let array = argument.expression.as(ArrayExprSyntax.self) {
                        value = array.elements.map { $0.expression.trimmedDescription }
                    }
                default: continue
                }
            }
            return (minCount, maxCount, key, value)
        }
        return (nil, nil, [], [])
    }



    private static func diagnoseDeclarationIssues(
        binding: PatternBindingSyntax,
        variable: VariableDeclSyntax,
        propertyName: String,
        identifier: TokenSyntax,
        context: some MacroExpansionContext
    ) {
        if let type = binding.typeAnnotation?.type.trimmedDescription {
            let checks: [(String, (String) -> Bool, String)] = [
                ("SBJString", { supportsLeafType($0, allowed: stringTypes, allowArray: true) }, "String or a collection of String"),
                ("SBJInteger", { supportsLeafType($0, allowed: integerTypes, allowArray: true) }, "an integer type or a collection of integers"),
                ("SBJNumber", { supportsLeafType($0, allowed: numberTypes, allowArray: true) }, "Float, Double, CGFloat, Decimal, or a collection of those types"),
                ("SBJOptional", { isOptionalType($0) }, "an Optional property"),
                ("SBJArray", { isArrayType($0) }, "an Array property"),
                ("SBJSet", { isSetType($0) }, "a Set property"),
                ("SBJDictionary", { isDictionaryType($0) }, "a Dictionary property"),
                ("SBJUUID", { supportsLeafType($0, allowed: uuidTypes) }, "UUID or UUID?"),
                ("SBJDate", { supportsLeafType($0, allowed: dateTypes) }, "Date or Date?"),
                ("SBJURL", { supportsLeafType($0, allowed: ["URL", "Foundation.URL"]) }, "URL or URL?"),
                ("SBJData", { supportsLeafType($0, allowed: dataTypes) }, "Data or Data?"),
                ("SBJColorPresentation", { supportsLeafType($0, allowed: colorTypes) }, "CodableColor or CodableColor?")
            ]
            for (annotation, accepts, expectation) in checks where hasAttribute(named: annotation, on: variable) {
                if !accepts(type), isKnownSBJTypeSyntax(type) {
                    context.diagnose(Diagnostic(
                        node: Syntax(identifier),
                        message: InvalidAnnotationDeclarationDiagnostic(
                            annotation: annotation,
                            propertyName: propertyName,
                            detail: "requires \(expectation); found '\(type)'"
                        )
                    ))
                }
            }
        }

        let text = editorTextConstraints(on: variable)
        diagnoseMinMax(annotation: "SBJString", propertyName: propertyName, min: text.minLength, max: text.maxLength, identifier: identifier, context: context)

        let array = arrayOptions(on: variable)
        diagnoseMinMax(annotation: "SBJArray", propertyName: propertyName, min: array.minCount, max: array.maxCount, identifier: identifier, context: context)
        let set = setOptions(on: variable)
        diagnoseMinMax(annotation: "SBJSet", propertyName: propertyName, min: set.minCount, max: set.maxCount, identifier: identifier, context: context)
        if hasAnnotation("SBJDictionary", on: variable) {
            for element in variable.attributes {
                guard case .attribute(let attr) = element,
                      attr.attributeName.trimmedDescription == "SBJDictionary",
                      let args = attr.arguments,
                      case .argumentList(let arguments) = args else { continue }
                for argument in arguments where argument.label?.text == "key" || argument.label?.text == "value" {
                    if argument.expression.as(ArrayExprSyntax.self) == nil {
                        context.diagnose(Diagnostic(node: Syntax(argument.expression),
                            message: InvalidAnnotationDeclarationDiagnostic(
                                annotation: "SBJDictionary", propertyName: propertyName,
                                detail: "requires a literal array for \(argument.label?.text ?? "member") rules")))
                    }
                }
            }
        }
        let dictionary = dictionaryOptions(on: variable)
        diagnoseMinMax(annotation: "SBJDictionary", propertyName: propertyName, min: dictionary.minCount, max: dictionary.maxCount, identifier: identifier, context: context)
        let data = dataOptions(on: variable)
        diagnoseMinMax(annotation: "SBJData", propertyName: propertyName, min: data.min, max: data.max, identifier: identifier, context: context)
        if let modulo = literalInt(data.modulo), modulo <= 0 {
            context.diagnose(Diagnostic(
                node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJData", propertyName: propertyName, detail: "modulo must be greater than zero")
            ))
        }

        if let allowed = urlAllowedKinds(on: variable), allowed.replacingOccurrences(of: " ", with: "") == "[]" {
            context.diagnose(Diagnostic(
                node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJURL", propertyName: propertyName, detail: "allowed must contain at least one URL kind")
            ))
        }

        let integerBounds = editorIntegerConstraints(on: variable)
        if let lower = literalInt(integerBounds.min), let upper = literalInt(integerBounds.max), lower > upper {
            context.diagnose(Diagnostic(node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJInteger", propertyName: propertyName, detail: "minimum cannot exceed maximum")))
        }
        let numberBounds = editorNumberConstraints(on: variable)
        if let lower = numberBounds.min.flatMap({ Double($0.replacingOccurrences(of: "_", with: "")) }),
           let upper = numberBounds.max.flatMap({ Double($0.replacingOccurrences(of: "_", with: "")) }), lower > upper {
            context.diagnose(Diagnostic(node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJNumber", propertyName: propertyName, detail: "minimum cannot exceed maximum")))
        }
        if let range = editorIntegerConstraints(on: variable).range,
           let (lower, upper) = literalIntRange(range), lower > upper {
            context.diagnose(Diagnostic(
                node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJInteger", propertyName: propertyName, detail: "range lower bound cannot exceed upper bound")
            ))
        }
        if let range = editorNumberConstraints(on: variable).range,
           let (lower, upper) = literalDoubleRange(range), lower > upper {
            context.diagnose(Diagnostic(
                node: Syntax(identifier),
                message: InvalidAnnotationDeclarationDiagnostic(annotation: "SBJNumber", propertyName: propertyName, detail: "range lower bound cannot exceed upper bound")
            ))
        }
    }

    private static let stringTypes: Set<String> = ["String", "Swift.String"]
    private static let integerTypes: Set<String> = [
        "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
        "Swift.Int", "Swift.Int8", "Swift.Int16", "Swift.Int32", "Swift.Int64", "Swift.UInt", "Swift.UInt8", "Swift.UInt16", "Swift.UInt32", "Swift.UInt64"
    ]
    private static let numberTypes: Set<String> = ["Double", "Float", "CGFloat", "Decimal", "Swift.Double", "Swift.Float", "Foundation.Decimal", "CoreGraphics.CGFloat"]
    private static let uuidTypes: Set<String> = ["UUID", "Foundation.UUID"]
    private static let dateTypes: Set<String> = ["Date", "Foundation.Date"]
    private static let dataTypes: Set<String> = ["Data", "Foundation.Data"]
    private static let colorTypes: Set<String> = ["CodableColor"]

    private static func normalizedType(_ type: String) -> String {
        type.replacingOccurrences(of: " ", with: "")
    }

    private static func isOptionalType(_ type: String) -> Bool {
        let t = normalizedType(type)
        return t.hasSuffix("?") || t.hasPrefix("Optional<") || t.hasPrefix("Swift.Optional<")
    }

    private static func unwrapOptional(_ type: String) -> String {
        let t = normalizedType(type)
        if t.hasSuffix("?") { return String(t.dropLast()) }
        for prefix in ["Optional<", "Swift.Optional<"] where t.hasPrefix(prefix) && t.hasSuffix(">") {
            return String(t.dropFirst(prefix.count).dropLast())
        }
        return t
    }

    private static func isArrayType(_ type: String) -> Bool {
        let t = unwrapOptional(type)
        return (t.hasPrefix("[") && t.hasSuffix("]") && !t.contains(":")) || t.hasPrefix("Array<") || t.hasPrefix("Swift.Array<")
    }

    private static func isSetType(_ type: String) -> Bool {
        let t = unwrapOptional(type)
        return t.hasPrefix("Set<") || t.hasPrefix("Swift.Set<")
    }

    private static func isDictionaryType(_ type: String) -> Bool {
        let t = unwrapOptional(type)
        return (t.hasPrefix("[") && t.hasSuffix("]") && t.contains(":")) || t.hasPrefix("Dictionary<") || t.hasPrefix("Swift.Dictionary<")
    }

    private static func arrayElementType(_ type: String) -> String? {
        let t = unwrapOptional(type)
        if t.hasPrefix("[") && t.hasSuffix("]") && !t.contains(":") { return String(t.dropFirst().dropLast()) }
        for prefix in ["Array<", "Swift.Array<"] where t.hasPrefix(prefix) && t.hasSuffix(">") {
            return String(t.dropFirst(prefix.count).dropLast())
        }
        return nil
    }

    private static func supportsLeafType(_ type: String, allowed: Set<String>, allowArray: Bool = false) -> Bool {
        let leaf = unwrapOptional(type)
        if allowed.contains(leaf) { return true }
        if allowArray, let element = arrayElementType(leaf) { return allowed.contains(unwrapOptional(element)) }
        return false
    }

    private static func isKnownSBJTypeSyntax(_ type: String) -> Bool {
        let leaf = unwrapOptional(type)
        let scalars = stringTypes.union(integerTypes).union(numberTypes).union(uuidTypes).union(dateTypes).union(dataTypes).union(colorTypes).union(["Bool", "Swift.Bool", "URL", "Foundation.URL"])
        if scalars.contains(leaf) { return true }
        if isArrayType(leaf) || isSetType(leaf) || isDictionaryType(leaf) { return true }
        return false
    }

    private static func literalInt(_ expression: String?) -> Int? {
        guard let expression else { return nil }
        return Int(expression.replacingOccurrences(of: "_", with: ""))
    }

    private static func literalIntRange(_ expression: String) -> (Int, Int)? {
        let pieces = expression.components(separatedBy: "...")
        guard pieces.count == 2,
              let lower = literalInt(pieces[0]),
              let upper = literalInt(pieces[1]) else { return nil }
        return (lower, upper)
    }

    private static func literalDoubleRange(_ expression: String) -> (Double, Double)? {
        let pieces = expression.components(separatedBy: "...")
        guard pieces.count == 2 else { return nil }
        let lowerText = pieces[0].replacingOccurrences(of: "_", with: "")
        let upperText = pieces[1].replacingOccurrences(of: "_", with: "")
        guard let lower = Double(lowerText), let upper = Double(upperText) else { return nil }
        return (lower, upper)
    }

    private static func diagnoseMinMax(
        annotation: String,
        propertyName: String,
        min: String?,
        max: String?,
        identifier: TokenSyntax,
        context: some MacroExpansionContext
    ) {
        let minValue = literalInt(min)
        let maxValue = literalInt(max)
        if let minValue, minValue < 0 {
            context.diagnose(Diagnostic(node: Syntax(identifier), message: InvalidAnnotationDeclarationDiagnostic(annotation: annotation, propertyName: propertyName, detail: "minimum cannot be negative")))
        }
        if let maxValue, maxValue < 0 {
            context.diagnose(Diagnostic(node: Syntax(identifier), message: InvalidAnnotationDeclarationDiagnostic(annotation: annotation, propertyName: propertyName, detail: "maximum cannot be negative")))
        }
        if let minValue, let maxValue, minValue > maxValue {
            context.diagnose(Diagnostic(node: Syntax(identifier), message: InvalidAnnotationDeclarationDiagnostic(annotation: annotation, propertyName: propertyName, detail: "minimum cannot exceed maximum")))
        }
    }

    private static func dataOptions(on variable: VariableDeclSyntax) -> (min: String?, max: String?, modulo: String?) {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJData" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else {
                return (nil, nil, nil)
            }
            var min: String?
            var max: String?
            var modulo: String?
            for argument in arguments {
                switch argument.label?.text {
                case "min": min = argument.expression.trimmedDescription
                case "max": max = argument.expression.trimmedDescription
                case "modulo": modulo = argument.expression.trimmedDescription
                default: continue
                }
            }
            return (min, max, modulo)
        }
        return (nil, nil, nil)
    }

    private static func urlAllowedKinds(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJURL" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return nil }
            for argument in arguments where argument.label?.text == "allowed" {
                return argument.expression.trimmedDescription
            }
            return nil
        }
        return nil
    }

    private static func uuidNonzero(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJUUID" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return "true" }
            for argument in arguments where argument.label?.text == "nonzero" {
                return argument.expression.trimmedDescription
            }
            return "true"
        }
        return nil
    }

    private static func durationUnits(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element,
                  attribute.attributeName.trimmedDescription == "SBJDuration" else { continue }
            guard let raw = attribute.arguments,
                  case .argumentList(let arguments) = raw else {
                return ".milliseconds ... .day"
            }
            return arguments.first(where: { $0.label?.text == "units" })?
                .expression.trimmedDescription ?? ".milliseconds ... .day"
        }
        return nil
    }

    private static func dateRange(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJDate" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return nil }
            for argument in arguments where argument.label?.text == "range" {
                return argument.expression.trimmedDescription
            }
        }
        return nil
    }

    private static func colorAlpha(on variable: VariableDeclSyntax) -> String? {
        for element in variable.attributes {
            guard case .attribute(let attribute) = element else { continue }
            guard attribute.attributeName.trimmedDescription == "SBJColorPresentation" else { continue }
            guard let rawArguments = attribute.arguments,
                  case .argumentList(let arguments) = rawArguments else { return nil }
            for argument in arguments where argument.label?.text == "alpha" {
                return argument.expression.trimmedDescription
            }
        }
        return nil
    }

    private static func propertyKind(for binding: PatternBindingSyntax, variable: VariableDeclSyntax) -> String {
        if let type = binding.typeAnnotation?.type.trimmedDescription {
            return propertyKind(forTypeDescription: type)
        }

        // A rule annotation may still provide a useful syntactic type category when
        // Swift inferred the stored property's type from its initializer. The
        // annotation is not required for participation; this is only metadata detail.
        let annotationKinds: [(String, String)] = [
            ("SBJString", ".text"), ("SBJInteger", ".integer"), ("SBJNumber", ".number"),
            ("SBJOptional", ".optional"), ("SBJArray", ".array"), ("SBJSet", ".set"),
            ("SBJDictionary", ".dictionary"), ("SBJURL", ".url"), ("SBJUUID", ".uuid"),
            ("SBJDate", ".date"), ("SBJData", ".data")
        ]
        if let match = annotationKinds.first(where: { hasAttribute(named: $0.0, on: variable) }) {
            return match.1
        }

        if let initializer = binding.initializer?.value.trimmedDescription {
            if initializer == "true" || initializer == "false" { return ".bool" }
            if initializer.hasPrefix("URL(") { return ".url" }
            if initializer.hasPrefix("UUID(") { return ".uuid" }
            if initializer.hasPrefix("Date(") { return ".date" }
            if initializer.hasPrefix("Data(") { return ".data" }
            if initializer.hasPrefix("CodableColor(") { return ".color" }
            if initializer.hasPrefix("[") && initializer.hasSuffix("]") {
                return initializer.contains(":") ? ".dictionary" : ".array"
            }
            if initializer.first == "\"" { return ".text" }
        }
        return ".inferred"
    }

    private static func propertyKind(forTypeDescription type: String) -> String {
        let compact = type.replacingOccurrences(of: " ", with: "")
        if compact.hasSuffix("?") || compact.hasPrefix("Optional<") { return ".optional" }
        if compact.hasPrefix("Array<") { return ".array" }
        if compact.hasPrefix("Set<") { return ".set" }
        if compact.hasPrefix("Dictionary<") { return ".dictionary" }
        if compact.hasPrefix("[") && compact.hasSuffix("]") {
            return compact.contains(":") ? ".dictionary" : ".array"
        }
        switch compact {
        case "String", "Swift.String": return ".text"
        case "Bool", "Swift.Bool": return ".bool"
        case "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
             "Swift.Int", "Swift.Int8", "Swift.Int16", "Swift.Int32", "Swift.Int64", "Swift.UInt", "Swift.UInt8", "Swift.UInt16", "Swift.UInt32", "Swift.UInt64": return ".integer"
        case "Double", "Float", "CGFloat", "Decimal", "Swift.Double", "Swift.Float": return ".number"
        case "URL", "Foundation.URL": return ".url"
        case "UUID", "Foundation.UUID": return ".uuid"
        case "Date", "Foundation.Date": return ".date"
        case "Data", "Foundation.Data": return ".data"
        case "CodableColor": return ".color"
        default: return ".inferred"
        }
    }

    private static func keyPathPropertyName(from expression: String) -> String? {
        guard expression.hasPrefix("\\") else { return nil }
        let body = String(expression.dropFirst())
        guard let component = body.split(separator: ".").last, !component.isEmpty else {
            return nil
        }
        return String(component)
    }

    private static func hasAttribute(named name: String, on variable: VariableDeclSyntax) -> Bool {
        variable.attributes.contains { element in
            guard case .attribute(let attribute) = element else { return false }
            return attribute.attributeName.trimmedDescription == name || attribute.attributeName.trimmedDescription.hasSuffix("." + name)
        }
    }

    // The same annotation translator serves primary declarations and structural extensions.
    public static func propertyDescription(
        variable: VariableDeclSyntax, binding: PatternBindingSyntax,
        rootType: String, defaultVisibility: String = ".internalAccess", in context: some MacroExpansionContext
    ) -> (entry: String, invariants: [String])? {
        guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self) else { return nil }
        let name = identifier.identifier.text
        let computed = isComputed(binding) && !hasAttribute(named: "ObservationTracked", on: variable)
        let writable = isWritable(variable, binding: binding)
        var constraintMetadata: [String] = []
        var hintMetadata: [String] = []
        var invariantStatements: [String] = []
        let kind = propertyKind(for: binding, variable: variable)
        diagnoseDeclarationIssues(
            binding: binding,
            variable: variable,
            propertyName: name,
            identifier: identifier.identifier,
            context: context
        )

        // Structural content and invariant generation is independent of
        // presentation eligibility. Read-only and excluded properties
        // remain part of the declared model and are validated when a
        // consumer explicitly invokes the invariant.
        let arrayOptions = arrayOptions(on: variable)
        let setOptions = setOptions(on: variable)
        let elementName = elementName(on: variable, annotation: "SBJArray")
            ?? elementName(on: variable, annotation: "SBJSet")
            ?? elementName(on: variable, annotation: "SBJDictionary")
        if let elementName {
            invariantStatements.append("try SBJInvariantCheck.validate(\(name), at: keyPath.appending(\\\(rootType).\(name)), itemTitleKey: \(elementName))")
        } else {
            invariantStatements.append("try SBJInvariantCheck.validate(\(name), at: keyPath.appending(\\\(rootType).\(name)))")
        }

        let fieldPresentations = fieldPresentations(on: variable)
        if let presentation = fieldPresentations.first {
            hintMetadata.append(".fieldPresentation(SBJFieldPresentationValue(autoExpand: \(presentation.autoExpand), exclude: \(presentation.exclude)))")
        }
        if (isArrayType(binding.typeAnnotation?.type.trimmedDescription ?? "") || isSetType(binding.typeAnnotation?.type.trimmedDescription ?? "")), fieldPresentations.count > 1 {
            let element = fieldPresentations[1]
            hintMetadata.append(".elementFieldPresentation(SBJFieldPresentationValue(autoExpand: \(element.autoExpand), exclude: \(element.exclude)))")
        }
        if hasAnnotation("SBJStringPresentation", on: variable) {
            let textInput = textInputOptions(on: variable)
            let style = textStyle(on: variable) ?? ".singleLine"
            let autocorrect = textInput.autocorrect ?? ".automatic"
            let capitalization = textInput.capitalization ?? ".automatic"
            hintMetadata.append(".stringPresentation(SBJStringPresentationValue(style: \(style), autocorrect: \(autocorrect), capitalization: \(capitalization)))")
        }
        let textConstraints = editorTextConstraints(on: variable)
        let extraTextRules = textConstraints.allowedValues != nil || textConstraints.pattern != nil
        if extraTextRules {
            let rules = "SBJStringRules(minLength: \(textConstraints.minLength ?? "nil"), maxLength: \(textConstraints.maxLength ?? "nil"), trimming: \(textConstraints.trimming ?? ".none"), allowedValues: \(textConstraints.allowedValues ?? "nil"), pattern: \(textConstraints.pattern ?? "nil"))"
            invariantStatements.append("try SBJInvariantCheck.requireStringRules(\(name), rule: \(rules), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".stringRules(\(rules))")
        } else {
            if textConstraints.minLength != nil || textConstraints.maxLength != nil || textConstraints.trimming != nil {
                let minLength = textConstraints.minLength ?? "nil"
                let maxLength = textConstraints.maxLength ?? "nil"
                if let trimming = textConstraints.trimming {
                    invariantStatements.append("try SBJInvariantCheck.requireText(\(name), minLength: \(minLength), maxLength: \(maxLength), trimming: \(trimming), at: keyPath.appending(\\\(rootType).\(name)))")
                } else {
                    invariantStatements.append("try SBJInvariantCheck.requireText(\(name), minLength: \(minLength), maxLength: \(maxLength), at: keyPath.appending(\\\(rootType).\(name)))")
                }
            }
            if hasAnnotation("SBJString", on: variable) {
                constraintMetadata.append(".stringRules(SBJStringRules(minLength: \(textConstraints.minLength ?? "nil"), maxLength: \(textConstraints.maxLength ?? "nil"), trimming: \(textConstraints.trimming ?? ".none")))")
            }
        }
        let integerConstraints = editorIntegerConstraints(on: variable)
        if let integerRange = integerConstraints.range {
            invariantStatements.append("try SBJInvariantCheck.requireRange(\(name), \(integerRange), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".integerRules(SBJIntegerRules(range: \(integerRange)))")
        }
        if let integerMinimum = integerConstraints.min {
            invariantStatements.append("try SBJInvariantCheck.requireMinimum(\(name), \(integerMinimum), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let integerMaximum = integerConstraints.max {
            invariantStatements.append("try SBJInvariantCheck.requireMaximum(\(name), \(integerMaximum), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let minimum = integerConstraints.min, let maximum = integerConstraints.max {
            constraintMetadata.append(".integerRules(SBJIntegerRules(min: \(minimum), max: \(maximum)))")
        } else if let minimum = integerConstraints.min {
            constraintMetadata.append(".integerRules(SBJIntegerRules(min: \(minimum)))")
        } else if let maximum = integerConstraints.max {
            constraintMetadata.append(".integerRules(SBJIntegerRules(max: \(maximum)))")
        }
        let numberConstraints = editorNumberConstraints(on: variable)
        if let numberRange = numberConstraints.range {
            invariantStatements.append("try SBJInvariantCheck.requireRange(\(name), \(numberRange), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".numberRules(SBJNumberRules(range: \(numberRange)))")
        }
        if let numberMinimum = numberConstraints.min {
            invariantStatements.append("try SBJInvariantCheck.requireMinimum(\(name), \(numberMinimum), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let numberMaximum = numberConstraints.max {
            invariantStatements.append("try SBJInvariantCheck.requireMaximum(\(name), \(numberMaximum), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let minimum = numberConstraints.min, let maximum = numberConstraints.max {
            constraintMetadata.append(".numberRules(SBJNumberRules(min: \(minimum), max: \(maximum)))")
        } else if let minimum = numberConstraints.min {
            constraintMetadata.append(".numberRules(SBJNumberRules(min: \(minimum)))")
        } else if let maximum = numberConstraints.max {
            constraintMetadata.append(".numberRules(SBJNumberRules(max: \(maximum)))")
        }
        if let unitMutable = unitValueMutable(on: variable) {
            constraintMetadata.append(".unitMutable(\(unitMutable))")
        }
        if let defaultUnit = unitValueDefault(on: variable) {
            constraintMetadata.append(".defaultUnit(SBJDefaultUnit(\(defaultUnit)))")
        }
        if let requiredUnit = unitValueRequired(on: variable) {
            constraintMetadata.append(".requiredUnit(SBJDefaultUnit(\(requiredUnit)))")
            invariantStatements.append("try SBJInvariantCheck.requireUnit(\(name), \(requiredUnit), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let unitSystem = unitValueSystem(on: variable) {
            constraintMetadata.append(".unitSystem(\(unitSystem))")
            invariantStatements.append("try SBJInvariantCheck.requireUnitSystem(\(name), \(unitSystem), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let unitMinimum = unitValueMinimum(on: variable) {
            constraintMetadata.append(".unitMinimum(\(unitMinimum))")
            invariantStatements.append("try SBJInvariantCheck.requireMinimum(\(name), \(unitMinimum), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let required = editorOptionalRequired(on: variable) {
            invariantStatements.append("try SBJInvariantCheck.requirePresent(\(name), required: \(required), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".optionalRules(SBJOptionalRules(required: \(required)))")
        }
        if arrayOptions.unique == "true", arrayOptions.uniqueBy != nil {
            context.diagnose(
                Diagnostic(
                    node: Syntax(identifier.identifier),
                    message: ConflictingArrayUniquenessDiagnostic(name: name)
                )
            )
        }
        if arrayOptions.minCount != nil || arrayOptions.maxCount != nil || arrayOptions.sorted != nil {
            let minCount = arrayOptions.minCount ?? "nil"
            let maxCount = arrayOptions.maxCount ?? "nil"
            if arrayOptions.minCount != nil || arrayOptions.maxCount != nil {
                invariantStatements.append("try SBJInvariantCheck.requireCount(\(name), minCount: \(minCount), maxCount: \(maxCount), at: keyPath.appending(\\\(rootType).\(name)))")
            }
            let sorted = arrayOptions.sorted ?? "nil"
            constraintMetadata.append(".arrayRules(SBJArrayRules(minCount: \(minCount), maxCount: \(maxCount), sorted: \(sorted)))")
            if let sorted = arrayOptions.sorted {
                invariantStatements.append("try SBJInvariantCheck.requireSorted(\(name), direction: \(sorted), at: keyPath.appending(\\\(rootType).\(name)))")
            }
        }
        if arrayOptions.unique == "true", arrayOptions.uniqueBy == nil {
            invariantStatements.append("try SBJInvariantCheck.requireUnique(\(name), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".unique")
        }
        if let uniqueBy = arrayOptions.uniqueBy {
            invariantStatements.append("try SBJInvariantCheck.requireUnique(\(name), by: \(uniqueBy), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".uniqueBy(\(swiftStringLiteral(uniqueBy)))")
            hintMetadata.append(".elementIdentity(\(uniqueBy))")
        }

        if setOptions.minCount != nil || setOptions.maxCount != nil {
            let minCount = setOptions.minCount ?? "nil"
            let maxCount = setOptions.maxCount ?? "nil"
            invariantStatements.append("try SBJInvariantCheck.requireCount(\(name), minCount: \(minCount), maxCount: \(maxCount), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".setRules(SBJSetRules(minCount: \(minCount), maxCount: \(maxCount)))")
        }

        let dictionaryOptions = dictionaryOptions(on: variable)
        for (target, rules) in [("key", dictionaryOptions.key), ("value", dictionaryOptions.value)] {
            for rule in rules {
                // Preserve each member rule in the public structural schema.
                // The Swift type checker still validates the generated invariant.
                if let metadata = dictionaryMemberRuleMetadata(rule) {
                    let role = target == "key" ? "dictionaryKeyRule" : "dictionaryValueRule"
                    constraintMetadata.append(".\(role)(\(metadata))")
                }
                // The generated overloaded call accepts only rule types
                // compatible with the dictionary's actual member type.
                let entry = target == "key" ? "entry.key" : "entry.value"
                let path = "keyPath.appending(\\\(rootType).\(name)).appending(key: entry.key)"
                invariantStatements.append("for entry in \(name) { try SBJInvariantCheck.requireDictionaryMember(\(entry), rule: \(rule), at: \(path)) }")
            }
        }
        if dictionaryOptions.minCount != nil || dictionaryOptions.maxCount != nil {
            let minCount = dictionaryOptions.minCount ?? "nil"
            let maxCount = dictionaryOptions.maxCount ?? "nil"
            invariantStatements.append("try SBJInvariantCheck.requireCount(\(name), minCount: \(minCount), maxCount: \(maxCount), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".dictionaryRules(SBJDictionaryRules(minCount: \(minCount), maxCount: \(maxCount)))")
        }

        let dataOptions = dataOptions(on: variable)
        if dataOptions.min != nil || dataOptions.max != nil || dataOptions.modulo != nil {
            let min = dataOptions.min ?? "nil"
            let max = dataOptions.max ?? "nil"
            let modulo = dataOptions.modulo ?? "nil"
            invariantStatements.append("try SBJInvariantCheck.requireData(\(name), min: \(min), max: \(max), modulo: \(modulo), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".dataRules(SBJDataRules(min: \(min), max: \(max), modulo: \(modulo)))")
        }

        if uuidNonzero(on: variable) == "true" {
            invariantStatements.append("try SBJInvariantCheck.requireNonzero(\(name), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".uuidRules(SBJUUIDRules(nonzero: true))")
        }

        if let durationUnits = durationUnits(on: variable) {
            constraintMetadata.append(".durationRules(SBJDurationRules(units: \(durationUnits)))")
            invariantStatements.append("try SBJInvariantCheck.requireDuration(\(name), units: \(durationUnits), at: keyPath.appending(\\\(rootType).\(name)))")
        }
        if let dateRange = dateRange(on: variable) {
            invariantStatements.append("try SBJInvariantCheck.requireRange(\(name), \(dateRange), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".dateRules(SBJDateRules(range: \(dateRange)))")
        }
        if let allowedURLKinds = urlAllowedKinds(on: variable) {
            invariantStatements.append("try SBJInvariantCheck.requireURL(\(name), allowed: \(allowedURLKinds), at: keyPath.appending(\\\(rootType).\(name)))")
            constraintMetadata.append(".urlRules(SBJURLRules(allowed: \(allowedURLKinds)))")
        }

        if let colorAlpha = colorAlpha(on: variable) {
            hintMetadata.append(".colorPresentation(SBJColorPresentationValue(alpha: \(colorAlpha)))")
        }

        if hasAnnotation("SBJDictionaryPresentation", on: variable) {
            let presentation = dictionaryPresentationOptions(on: variable)
            hintMetadata.append(".dictionaryPresentation(SBJDictionaryPresentationValue(key: \(presentation.key), value: \(presentation.value), insertable: \(presentation.insertable), removable: \(presentation.removable), sort: \(presentation.sort), sortBy: \(presentation.sortBy)))")
        }
        if hasAnnotation("SBJSetPresentation", on: variable) {
            let insertable = collectionPresentationOption("insertable", annotation: "SBJSetPresentation", on: variable) ?? "true"
            let removable = collectionPresentationOption("removable", annotation: "SBJSetPresentation", on: variable) ?? "true"
            let sort = collectionPresentationOption("sort", annotation: "SBJSetPresentation", on: variable) == "true" ? "nil" : (collectionPresentationOption("sort", annotation: "SBJSetPresentation", on: variable) ?? "nil")
            hintMetadata.append(".setPresentation(SBJSetPresentationValue(insertable: \(insertable), removable: \(removable), sort: \(sort)))")
        }
        if hasAnnotation("SBJArrayPresentation", on: variable) {
            let insertable = collectionPresentationOption("insertable", on: variable) ?? "true"
            let removable = collectionPresentationOption("removable", on: variable) ?? "true"
            let reorderable = collectionPresentationOption("reorderable", on: variable) ?? "true"
            hintMetadata.append(".arrayPresentation(SBJArrayPresentationValue(insertable: \(insertable), removable: \(removable), reorderable: \(reorderable)))")
        }
        if let elementName {
            hintMetadata.append(".elementName(\(elementName))")
        }
        if let optionalName = Self.elementName(on: variable, annotation: "SBJOptional") {
            hintMetadata.append(".optionalElementName(\(optionalName))")
        }

        let dictionaryKeyGenerator: String
        if let expression = collectionPresentationOption("keyGenerator", annotation: "SBJDictionary", on: variable), expression != "true", expression != "nil" {
            dictionaryKeyGenerator = "SBJDictionaryKeyGenerator(for: \\\(rootType).\(name), \(expression))"
        } else {
            dictionaryKeyGenerator = "nil"
        }
        let constraints = constraintMetadata.joined(separator: ", ")
        let hints = hintMetadata.joined(separator: ", ")
        let visibility: String
        switch variable.modifiers.first(where: { $0.detail == nil && ["public", "open", "package", "internal", "private", "fileprivate"].contains($0.name.text) })?.name.text {
        case "public", "open": visibility = ".publicAccess"
        case "package": visibility = ".packageAccess"
        case "internal", "private", "fileprivate": visibility = ".internalAccess"
        default: visibility = defaultVisibility
        }
        let entry = "SBJPropertyMetadata<\(rootType)>(sourceName: \"\(name)\", displayName: \(fieldDisplayName(on: variable, fallback: name)), keyPath: \\\(rootType).\(name), kind: \(kind), storage: \(computed ? ".computed" : ".stored"), visibility: \(visibility), access: \(writable ? ".readWrite" : ".readOnly"), constraints: [\(constraints)], hints: [\(hints)], dictionaryKeyGenerator: \(dictionaryKeyGenerator), info: \(rootType).propertyNomenclature(for: \\\(rootType).\(name)), validate: { _sbjRoot, _sbjPath in let \(name) = _sbjRoot.\(name); \(invariantStatements.map { $0.replacingOccurrences(of: "keyPath.appending", with: "_sbjPath.appending") }.joined(separator: "; ")) })"

        return (entry, invariantStatements)
    }

    /// Examine every conditional branch, including nested conditionals, for instance storage.
    private static func containsConditionalStoredState(_ conditional: IfConfigDeclSyntax, forComparison: Bool = false) -> Bool {
        for clause in conditional.clauses {
            guard let members = clause.elements?.as(MemberBlockItemListSyntax.self) else { continue }
            for member in members {
                if let nested = member.decl.as(IfConfigDeclSyntax.self) {
                    if containsConditionalStoredState(nested, forComparison: forComparison) { return true }
                } else if let variable = member.decl.as(VariableDeclSyntax.self),
                          !variable.modifiers.contains(where: { ["static", "class"].contains($0.name.text) }),
                          variable.bindings.contains(where: { !isComputed($0) }),
                          !forComparison || !hasAttribute(named: "SBJExcludeFromStructuralEquivalence", on: variable) {
                    return true
                }
            }
        }
        return false
    }

    public static func isComputed(_ binding: PatternBindingSyntax) -> Bool {
        guard let block = binding.accessorBlock else { return false }
        switch block.accessors {
        case .getter: return true
        case .accessors(let list):
            return !list.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
        @unknown default: return true
        }
    }

    public static func isDiscoverable(_ variable: VariableDeclSyntax, binding: PatternBindingSyntax) -> Bool {
        guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
              !["hasContent", "_hasContent"].contains(name),
              !variable.modifiers.contains(where: {
                  ["static", "class", "lazy"].contains($0.name.text) ||
                  (["private", "fileprivate"].contains($0.name.text) && $0.detail == nil)
              }), !hasAttribute(named: "SBJExclude", on: variable) else { return false }
        if let block = binding.accessorBlock, case .accessors(let list) = block.accessors {
            if list.contains(where: { $0.accessorSpecifier.text == "get" &&
                ($0.modifiers.contains(where: { $0.name.text == "mutating" }) || $0.effectSpecifiers != nil) }) { return false }
        }
        return true
    }

    public static func isWritable(_ variable: VariableDeclSyntax, binding: PatternBindingSyntax) -> Bool {
        guard variable.bindingSpecifier.tokenKind != .keyword(.let),
              !variable.modifiers.contains(where: { $0.detail != nil && ["private", "fileprivate"].contains($0.name.text) }) else { return false }
        if !isComputed(binding) { return true }
        guard let block = binding.accessorBlock, case .accessors(let list) = block.accessors else { return false }
        return list.contains { ["set", "_modify"].contains($0.accessorSpecifier.text) }
    }


}


private struct UninspectableStateDiagnostic: DiagnosticMessage {
    var message: String { "SBJStructure cannot fully inspect lazy, destructured or conditional instance declarations; supply explicit state comparison and resource traversal when required" }
    var diagnosticID: MessageID { .init(domain: "SBJStructure", id: "uninspectableState") }
    var severity: DiagnosticSeverity { .warning }
}

private struct AmbiguousReconstructionInitializerDiagnostic: DiagnosticMessage {
    let count: Int
    var message: String {
        "Found \(count) complete reconstruction initializers; annotate the intended initializer with @SBJDesignatedInit or use Codable reconstruction"
    }
    var diagnosticID: MessageID {
        MessageID(domain: "SBJStructure.Initialization", id: "ambiguous-reconstruction")
    }
    var severity: DiagnosticSeverity { .warning }
}

private struct ConflictingArrayUniquenessDiagnostic: DiagnosticMessage {
    let name: String

    var message: String {
        "Array property '\(name)' cannot declare both unique: true and uniqueBy; choose one uniqueness rule"
    }

    var diagnosticID: MessageID {
        MessageID(domain: "SBJStructure.SBJArray", id: "conflicting-uniqueness")
    }

    var severity: DiagnosticSeverity { .error }
}

private struct InvalidAnnotationDeclarationDiagnostic: DiagnosticMessage {
    let annotation: String
    let propertyName: String
    let detail: String

    var message: String { "@\(annotation) on property '\(propertyName)' \(detail)" }
    var diagnosticID: MessageID { MessageID(domain: "SBJStructure.\(annotation)", id: "invalid-declaration") }
    var severity: DiagnosticSeverity { .error }
}

private enum SBJStructureMacroError: Error, CustomStringConvertible {
    case onlyStructsOrEnums
    case conflictingAnnotations
    case classMustBeFinal

    var description: String {
        switch self {
        case .onlyStructsOrEnums:
            return "@SBJStructure supports structs, enums and final classes; @SBJEditable supports structs and enums"
        case .classMustBeFinal:
            return "@SBJStructure requires a final class because structural metadata uses the concrete receiver type"
        case .conflictingAnnotations:
            return "Use either @SBJStructure or @SBJEditable, not both"
        }
    }
}
