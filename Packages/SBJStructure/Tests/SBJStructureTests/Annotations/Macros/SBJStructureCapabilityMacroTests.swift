import SBJStructureMacros
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacroExpansion
import Testing

struct SBJStructureCapabilityMacroTests {
	@Test
	func omittedCapabilitiesGenerateNeitherWitnessesNorConformances() throws {
		let declaration: DeclSyntax = """
			@SBJStructure(structuralEquivalence: false, hasContent: false)
			struct Inventory {
				var code = ""
			}
			"""
		let type = try #require(declaration.as(StructDeclSyntax.self))
		let attribute = try #require(type.attributes.first?.as(AttributeSyntax.self))
		let members = try SBJStructureMacro.expansion(
			of: attribute,
			providingMembersOf: type,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")
		let typeName: TypeSyntax = "Inventory"
		let extensions = try SBJStructureMacro.expansion(
			of: attribute,
			attachedTo: type,
			providingExtensionsOf: typeName,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")

		#expect(!members.contains("var hasContent:"))
		#expect(!members.contains("var _hasContent:"))
		#expect(!members.contains("func sbjStructuralEquals("))
		#expect(!members.contains("func _sbjStructuralEquals("))
		#expect(members.contains("func invariant("))
		#expect(members.contains("static func sbjDefaultValue()"))
		#expect(members.contains("SBJPropertyMetadata<Self>"))
		#expect(extensions.contains("SBJMutableStructure"))
		#expect(!extensions.contains("HasContentCheckable"))
		#expect(!extensions.contains("SBJStructuralComparable"))
	}

	@Test
	func associatedEnumCanDisableComparisonWhileKeepingContent() throws {
		let declaration: DeclSyntax = """
			@SBJStructure(structuralEquivalence: false, hasContent: true)
			enum Inventory {
				case code(String)
			}
			"""
		let type = try #require(declaration.as(EnumDeclSyntax.self))
		let attribute = try #require(type.attributes.first?.as(AttributeSyntax.self))
		let members = try SBJStructureMacro.expansion(
			of: attribute,
			providingMembersOf: type,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")
		let typeName: TypeSyntax = "Inventory"
		let extensions = try SBJStructureMacro.expansion(
			of: attribute,
			attachedTo: type,
			providingExtensionsOf: typeName,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")
		#expect(members.contains("var hasContent:"))
		#expect(!members.contains("func sbjStructuralEquals("))
		#expect(!members.contains("func _sbjStructuralEquals("))
		#expect(extensions.contains("SBJStructuredEnum"))
		#expect(extensions.contains("HasContentCheckable"))
		#expect(!extensions.contains("SBJStructuralComparable"))
	}
}
