import SBJStructureMacroSupport
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

/// Synthesizes static property-info lookup and discoverable computed descriptors from `fooInfo` members in an extension.
/// The generated extension lookup falls back to the primary type's `_nomenclature(for:)`.
public struct SBJStructureExtensionMacro: MemberMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let extensionDecl = declaration.as(ExtensionDeclSyntax.self) else {
            throw Error.onlyExtensions
        }

        var names: [String] = []
        var hasCustomPublicLookup = false
        for member in extensionDecl.memberBlock.members {
            if let function = member.decl.as(FunctionDeclSyntax.self),
               function.name.text == "propertyNomenclature",
               function.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }) {
                hasCustomPublicLookup = true
            }
            guard let variable = member.decl.as(VariableDeclSyntax.self),
                  variable.modifiers.contains(where: { $0.name.tokenKind == .keyword(.static) }) else {
                continue
            }
            for binding in variable.bindings {
                guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                      identifier.hasSuffix("Nomenclature"), identifier.count > 12 else {
                    continue
                }
                names.append(String(identifier.dropLast(12)))
            }
        }

        // Nomenclature declarations can name either properties or methods. Resolve
        // real key paths to their source names without initializing property metadata.
        // This avoids attempting to form a Swift key path to a method.
        let typeName = extensionDecl.extendedType.trimmedDescription
        let extensionProperties = extensionDecl.memberBlock.members.flatMap { member -> [String] in
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { return [] }
            return variable.bindings.compactMap { binding in
                guard SBJStructureGeneration.isDiscoverable(variable, binding: binding),
                      SBJStructureGeneration.isComputed(binding) else { return nil }
                return binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text
            }
        }
        let checks = extensionProperties.filter { names.contains($0) }.map { name in
            "if keyPath == \\\(typeName).\(name) { return Self.\(name)Nomenclature }"
        }.joined(separator: "\n")
        let cases = SBJMethodGeneration.nomenclatureCases(names)
        var members: [DeclSyntax] = [DeclSyntax(stringLiteral: """
        public static func _extensionNomenclature<Value>(for keyPath: KeyPath<\(typeName), Value>) -> SBJNomenclature? {
            \(checks)
            switch \(typeName)._sbjDeclaredPropertyName(for: keyPath) {
            \(cases)
            default: return \(typeName)._nomenclature(for: keyPath)
            }
        }
        """)]
        if !hasCustomPublicLookup {
            members.append(DeclSyntax(stringLiteral: """
            public static func propertyNomenclature<Value>(for keyPath: KeyPath<\(typeName), Value>) -> SBJNomenclature? {
                SBJNomenclatureResolver.resolve(\(typeName)._extensionNomenclature(for: keyPath), for: Value.self)
            }
            """))
        }
        var properties: [String] = []
        for member in extensionDecl.memberBlock.members {
            guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
            for binding in variable.bindings {
                guard !extensionDecl.modifiers.contains(where: { ["private", "fileprivate"].contains($0.name.text) }),
                      SBJStructureGeneration.isComputed(binding),
                      SBJStructureGeneration.isDiscoverable(variable, binding: binding),
                      let description = SBJStructureGeneration.propertyDescription(
                        variable: variable, binding: binding, rootType: typeName,
                        defaultVisibility: extensionDecl.modifiers.contains(where: { $0.name.text == "public" }) ? ".publicAccess" : extensionDecl.modifiers.contains(where: { $0.name.text == "package" }) ? ".packageAccess" : ".internalAccess",
                        in: context
                      ) else { continue }
                properties.append(description.entry)
            }
        }
        if !properties.isEmpty {
            let entries = properties.joined(separator: ",\n                ")
            members.append(DeclSyntax(stringLiteral: """
            public static var sbjProperties: [SBJPropertyMetadata<\(typeName)>] {
                \(typeName)._sbjDeclaredProperties + [
                    \(entries)
                ]
            }
            """))
        }
        members.append(contentsOf: SBJMethodGeneration.extensionMembers(of: extensionDecl, names: names))
        return members
    }

    private enum Error: Swift.Error {
        case onlyExtensions
    }
}
