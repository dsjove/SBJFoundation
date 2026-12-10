import Foundation
import SwiftSyntax
import SwiftSyntaxBuilder

/// Compile-time generation of candidate instance methods. Nomenclature opts
/// candidates into discovery when metadata is constructed. Only declarations whose
/// invocation can be represented as an ordinary synchronous Swift call are
/// emitted; unsupported syntax does not become a partially callable descriptor.
public enum SBJMethodGeneration {
    private static let infrastructureNames: Set<String> = [
        "invariant", "debugInvariant", "encode", "decode", "hash",
        "accessibilityItem", "propertyMetadata",
        "propertyNomenclature", "methodMetadata", "methodNomenclature"
    ]

    public static func entries(in declaration: some DeclGroupSyntax, rootType: String, defaultVisibility: String) -> [String] {
        if declaration.is(ExtensionDeclSyntax.self), declaration.modifiers.contains(where: { ["private", "fileprivate"].contains($0.name.text) }) { return [] }
        // Do not synthesize a synchronous, nonisolated call from an explicitly
        // global-actor-isolated owner. Isolation inherited via other mechanisms
        // is a reason to exclude the affected method with @SBJExclude.
        if declaration.attributes.contains(where: { element in
            element.as(AttributeSyntax.self)?.attributeName.trimmedDescription.hasSuffix("Actor") == true
        }) { return [] }
        let functions = declaration.memberBlock.members.compactMap { $0.decl.as(FunctionDeclSyntax.self) }
        // A fully typed direct call identifies ordinary overloads. If an unsupported
        // overload has the same Swift name/labels, conservatively omit that overload
        // family rather than accidentally dispatching to a generic or isolated method.
        let unsupported = functions.filter { !supported($0) }
        return functions.filter { method in
            supported(method) && !unsupported.contains { other in
                callKey(other) == callKey(method) &&
                    (other.genericParameterClause != nil || other.genericWhereClause != nil || signatureTypes(other) == signatureTypes(method))
            }
        }.map { entry($0, rootType: rootType, defaultVisibility: defaultVisibility) }
    }

    public static func declaredMembers(of declaration: some DeclGroupSyntax, access: String) -> [DeclSyntax] {
        let entries = entries(in: declaration, rootType: "Self", defaultVisibility: ".internalAccess")
        let names = nomenclatureNames(in: declaration)
        var result: [DeclSyntax] = []
        if !entries.isEmpty {
            result.append(DeclSyntax(stringLiteral: """
            \(access)static var _sbjDeclaredMethods: [SBJMethodMetadata<Self>] {
                [
                    \(entries.joined(separator: ",\n"))
                ].compactMap { $0 }
            }
            """))
        }
        let hasExplicitLookup = declaration.memberBlock.members.contains { member in
            member.decl.as(FunctionDeclSyntax.self)?.name.text == "_sbjDeclaredMethodNomenclature"
        }
        if !names.isEmpty && !hasExplicitLookup {
            let cases = nomenclatureCases(names)
            result.append(DeclSyntax(stringLiteral: """
            \(access)static func _sbjDeclaredMethodNomenclature(named name: String) -> SBJNomenclature? {
                switch name {
                \(cases)
                default: return nil
                }
            }
            """))
        }
        return result
    }

    public static func nomenclatureNames(in declaration: some DeclGroupSyntax) -> [String] {
        var seen = Set<String>()
        return declaration.memberBlock.members.flatMap { member -> [String] in
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  variable.modifiers.contains(where: { $0.name.text == "static" }) else { return [] }
            return variable.bindings.compactMap { binding -> String? in
                guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                      name.hasSuffix("Nomenclature"), name.count > 12 else { return nil }
                return String(name.dropLast(12))
            }
        }.filter { seen.insert($0).inserted }
    }

    /// Extension metadata and primary metadata use the same name convention.
    /// Explicit methodNomenclature overrides can distinguish overloads.
    public static func extensionMembers(of declaration: ExtensionDeclSyntax, names: [String]) -> [DeclSyntax] {
        let typeName = declaration.extendedType.trimmedDescription
        let defaultVisibility = declaration.modifiers.contains(where: { $0.name.text == "public" }) ? ".publicAccess" :
            declaration.modifiers.contains(where: { $0.name.text == "package" }) ? ".packageAccess" : ".internalAccess"
        let entries = entries(in: declaration, rootType: typeName, defaultVisibility: defaultVisibility)
        var result: [DeclSyntax] = []
        let hasCustomLookup = declaration.memberBlock.members.contains { member in
            guard let function = member.decl.as(FunctionDeclSyntax.self) else { return false }
            return function.name.text == "methodNomenclature" && function.modifiers.contains { $0.name.text == "static" }
        }
        if !names.isEmpty {
            result.append(DeclSyntax(stringLiteral: """
            public static func _extensionMethodNomenclature(named name: String) -> SBJNomenclature? {
                switch name {
                \(nomenclatureCases(names))
                default: return Self._sbjDeclaredMethodNomenclature(named: name)
                }
            }
            """))
            if !hasCustomLookup {
                result.append(DeclSyntax(stringLiteral: """
                public static func methodNomenclature(for method: SBJMethodIdentifier) -> SBJNomenclature? {
                    Self._extensionMethodNomenclature(named: method.sourceName)
                }
                """))
            }
        }
        if !entries.isEmpty {
            result.append(DeclSyntax(stringLiteral: """
            public static var sbjMethods: [SBJMethodMetadata<\(typeName)>] {
                Self._sbjDeclaredMethods + [
                    \(entries.joined(separator: ",\n"))
                ].compactMap { $0 }
            }
            """))
        }
        return result
    }

    public static func nomenclatureCases(_ names: [String]) -> String {
        names.map { "case \(literal($0)): return Self.\($0)Nomenclature" }.joined(separator: "\n")
    }

    private static func callKey(_ method: FunctionDeclSyntax) -> String {
        method.name.text + "(" + method.signature.parameterClause.parameters.map { $0.firstName.text }.joined(separator: ":") + ")"
    }

    private static func signatureTypes(_ method: FunctionDeclSyntax) -> [String] {
        method.signature.parameterClause.parameters.map { $0.type.trimmedDescription } +
            [method.signature.returnClause?.type.trimmedDescription ?? "Void"]
    }

    private static func supported(_ method: FunctionDeclSyntax) -> Bool {
        let name = method.name.text
        guard case .identifier = method.name.tokenKind,
              !name.hasPrefix("_"), !name.hasPrefix("sbj"), !infrastructureNames.contains(name),
              method.genericParameterClause == nil, method.genericWhereClause == nil,
              method.body != nil,
              method.modifiers.allSatisfy({ ["public", "package", "internal", "mutating", "nonmutating", "final"].contains($0.name.text) }),
              method.attributes.allSatisfy({ element in
                  guard let attribute = element.as(AttributeSyntax.self) else { return false }
                  return ["discardableResult", "inlinable", "usableFromInline", "inline"].contains(attribute.attributeName.trimmedDescription)
              }), method.signature.effectSpecifiers?.asyncSpecifier == nil,
              method.signature.effectSpecifiers?.throwsClause?.throwsSpecifier.text != "rethrows" else { return false }
        // A function/opaque/ownership-qualified/pack argument cannot safely be
        // expressed as a simple checked Any value. Reject it syntactically.
        for parameter in method.signature.parameterClause.parameters {
            guard parameter.ellipsis == nil, parameter.attributes.isEmpty, parameter.modifiers.isEmpty,
                  supportedType(parameter.type) else { return false }
        }
        if let type = method.signature.returnClause?.type, !supportedType(type) || type.trimmedDescription == "Never" { return false }
        return true
    }

    private static func supportedType(_ type: TypeSyntax) -> Bool {
        if let value = type.as(IdentifierTypeSyntax.self) {
            guard value.name.text != "Never" else { return false }
            return value.genericArgumentClause?.arguments.allSatisfy { $0.argument.as(TypeSyntax.self).map(supportedType) ?? false } ?? true
        }
        if let value = type.as(MemberTypeSyntax.self) {
            return supportedType(value.baseType) && (value.genericArgumentClause?.arguments.allSatisfy { $0.argument.as(TypeSyntax.self).map(supportedType) ?? false } ?? true)
        }
        if let value = type.as(OptionalTypeSyntax.self) { return supportedType(value.wrappedType) }
        if let value = type.as(ArrayTypeSyntax.self) { return supportedType(value.element) }
        if let value = type.as(DictionaryTypeSyntax.self) { return supportedType(value.key) && supportedType(value.value) }
        if let value = type.as(TupleTypeSyntax.self) { return value.elements.allSatisfy { $0.inoutKeyword == nil && $0.ellipsis == nil && supportedType($0.type) } }
        if let value = type.as(CompositionTypeSyntax.self) { return value.elements.allSatisfy { supportedType($0.type) } }
        if let value = type.as(SomeOrAnyTypeSyntax.self) { return value.someOrAnySpecifier.text == "any" && supportedType(value.constraint) }
        return false
    }

    private static func entry(_ method: FunctionDeclSyntax, rootType: String, defaultVisibility: String) -> String {
        let name = method.name.text
        let parameters = Array(method.signature.parameterClause.parameters)
        let metadata = parameters.enumerated().map { index, parameter in
            let local = parameter.secondName?.text ?? parameter.firstName.text
            let label = parameter.firstName.text == "_" ? "nil" : literal(unescaped(parameter.firstName.text))
            let type = parameter.type.trimmedDescription
            return ".init(name: \(literal(local == "_" ? "argument\(index + 1)" : unescaped(local))), label: \(label), valueType: (\(type)).self, defaultExpression: \(parameter.defaultValue.map { literal($0.value.trimmedDescription) } ?? "nil"))"
        }.joined(separator: ",\n")
        let bindings = parameters.enumerated().map { index, parameter in
            let type = parameter.type.trimmedDescription
            return "let _sbjArgument\(index): \(type) = try _sbjArguments.value(at: \(index), as: (\(type)).self)"
        }.joined(separator: "\n")
        let arguments = parameters.enumerated().map { index, parameter in
            let label = parameter.firstName.text == "_" ? "" : "\(parameter.firstName.trimmedDescription): "
            return label + "_sbjArgument\(index)"
        }.joined(separator: ", ")
        let returnType = method.signature.returnClause?.type.trimmedDescription ?? "Void"
        let mutating = method.modifiers.contains { $0.name.text == "mutating" }
        let throwing = method.signature.effectSpecifiers?.throwsClause != nil
        let visibility: String
        if method.modifiers.contains(where: { $0.name.text == "public" }) { visibility = ".publicAccess" }
        else if method.modifiers.contains(where: { $0.name.text == "package" }) { visibility = ".packageAccess" }
        else if method.modifiers.contains(where: { $0.name.text == "internal" }) { visibility = ".internalAccess" }
        else { visibility = defaultVisibility }
        return """
        SBJMethodMetadata<\(rootType)>(sourceName: \(literal(unescaped(name))), parameters: [\(metadata)],
            returnType: (\(returnType)).self, isMutating: \(mutating), isThrowing: \(throwing), visibility: \(visibility),
            invoke: { _sbjRoot, _sbjArguments in
                \(bindings)
                let _sbjResult: \(returnType) = \(throwing ? "try " : "")_sbjRoot.\(method.name.trimmedDescription)(\(arguments))
                return _sbjResult as Any
            })
        """
    }

    private static func unescaped(_ name: String) -> String { name.trimmingCharacters(in: CharacterSet(charactersIn: "`")) }
    private static func literal(_ value: String) -> String { String(reflecting: value) }
}
