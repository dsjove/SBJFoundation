import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

struct OutputProfileMacro: MemberMacro {
	static func expansion(
		of node: AttributeSyntax,
		providingMembersOf declaration: some DeclGroupSyntax,
		conformingTo protocols: [TypeSyntax],
		in context: some MacroExpansionContext
	) throws -> [DeclSyntax] {
		guard let profile = declaration.as(EnumDeclSyntax.self) else {
			throw MacroExpansionErrorMessage("@OutputProfile requires a configuration enum.")
		}
		var names: [String] = []
		var element: String?
		for item in profile.memberBlock.members {
			guard let variable = item.decl.as(VariableDeclSyntax.self),
				variable.bindingSpecifier.text == "let",
				variable.modifiers.contains(where: { $0.name.text == "static" }),
				variable.bindings.count == 1, let binding = variable.bindings.first,
				let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.trimmedDescription,
				name != "outputs", binding.initializer != nil,
				let type = binding.typeAnnotation?.type.trimmedDescription,
				element == nil || element == type else {
				throw MacroExpansionErrorMessage("Declare one explicitly typed static let per output, all of the same type.")
			}
			element = type
			names.append("Self." + name)
		}
		guard let element else { throw MacroExpansionErrorMessage("Declare at least one output.") }
		let access = profile.modifiers.first {
			["public", "package"].contains($0.name.text)
		}.map { $0.name.text + " " } ?? ""
		let list = names.joined(separator: ", ")
		return ["\(raw: access)static var outputs: [\(raw: element)] { [\(raw: list)] }"]
	}
}
