import Foundation
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros
import SBJStructureMacroSupport

/// Generates structural metadata without editor-specific declarations.
public struct SBJStructureMacro: MemberMacro, ExtensionMacro {
	public static func expansion(
		of node: AttributeSyntax,
		providingMembersOf declaration: some DeclGroupSyntax,
		conformingTo protocols: [TypeSyntax],
		in context: some MacroExpansionContext
	) throws -> [DeclSyntax] {
		_ = try booleanArgument("atomic", in: node, defaultValue: false)
		return try SBJStructureGeneration.members(
			of: declaration,
			in: context,
			layers: [],
			structuralEquivalence: booleanArgument("structuralEquivalence", in: node, defaultValue: true),
			hasContent: booleanArgument("hasContent", in: node, defaultValue: true)
		)
	}

	public static func expansion(
		of node: AttributeSyntax,
		attachedTo declaration: some DeclGroupSyntax,
		providingExtensionsOf type: some TypeSyntaxProtocol,
		conformingTo protocols: [TypeSyntax],
		in context: some MacroExpansionContext
	) throws -> [ExtensionDeclSyntax] {
		var extensions = try SBJStructureGeneration.extensions(
			of: declaration,
			type: type,
			layers: [],
			structuralEquivalence: booleanArgument("structuralEquivalence", in: node, defaultValue: true),
			hasContent: booleanArgument("hasContent", in: node, defaultValue: true)
		)
		if try booleanArgument("atomic", in: node, defaultValue: false), !extensions.isEmpty {
			let atomic: DeclSyntax = """
			extension \(type.trimmed): \(raw: SBJStructureGeneration.isolationPrefix(of: declaration))SBJAtomicStructuralValue {}
			"""
			extensions.append(atomic.cast(ExtensionDeclSyntax.self))
		}
		return extensions
	}

	private static func booleanArgument(
		_ name: String,
		in node: AttributeSyntax,
		defaultValue: Bool
	) throws -> Bool {
		guard case .argumentList(let arguments) = node.arguments,
			  let argument = arguments.first(where: { $0.label?.text == name }) else { return defaultValue }
		guard let literal = argument.expression.as(BooleanLiteralExprSyntax.self) else {
			throw BooleanArgumentError.literalRequired(name)
		}
		return literal.literal.text == "true"
	}

	private enum BooleanArgumentError: Error, CustomStringConvertible {
		case literalRequired(String)

		var description: String {
			switch self {
			case .literalRequired(let name): "SBJStructure \(name) must be a Boolean literal"
			}
		}
	}
}
