import SBJStructureMacros
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacroExpansion
import Testing

struct SBJReferenceClassMacroTests {
	@Test
	func classUsesConcreteKeyPathsAndCanonicalWitnesses() throws {
		let declaration: DeclSyntax = """
			@SBJStructure
			final class Pantry {
				var quantity = 4
				static let quantityNomenclature = SBJNomenclature(title: "Quantity")
			}
			"""
		let type = try #require(declaration.as(ClassDeclSyntax.self))
		let attribute = try #require(type.attributes.first?.as(AttributeSyntax.self))
		let members = try SBJStructureMacro.expansion(
			of: attribute,
			providingMembersOf: type,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")
		#expect(members.contains("SBJPropertyMetadata<Pantry>"))
		#expect(members.contains("if keyPath == \\Pantry.quantity"))
		#expect(members.contains("func sbjStructuralEquals(_ other: Pantry)"))
		#expect(members.contains("static func sbjDefaultValue()"))
		#expect(members.contains("Pantry.propertyNomenclature(for: \\Pantry.quantity)"))
		#expect(members.contains("Pantry.sbjProperties.contains"))
		#expect(members.contains("for property in Pantry.sbjProperties"))
		#expect(!members.contains("Self.propertyNomenclature(for:"))
		#expect(!members.contains("Self.sbjProperties"))
		#expect(!members.contains("KeyPath<Self"))
		#expect(!members.contains("switch keyPath as AnyKeyPath"))
	}

	@Test
	func extensionUsesConcreteRootForMetadataAndNomenclature() throws {
		let declaration: DeclSyntax = """
			@SBJStructureExtension
			extension Pantry {
				var doubledQuantity: Int { quantity * 2 }
				static let quantityNomenclature = SBJNomenclature(title: "Quantity")
				func adjust(by amount: Int) {}
				static let adjustNomenclature = SBJNomenclature(title: "Adjust")
			}
			"""
		let type = try #require(declaration.as(ExtensionDeclSyntax.self))
		let attribute = try #require(type.attributes.first?.as(AttributeSyntax.self))
		let members = try SBJStructureExtensionMacro.expansion(
			of: attribute,
			providingMembersOf: type,
			conformingTo: [],
			in: BasicMacroExpansionContext()
		).map(\.trimmedDescription).joined(separator: "\n")
		#expect(members.contains("Pantry._sbjDeclaredPropertyName(for: keyPath)"))
		#expect(members.contains("Pantry._nomenclature(for: keyPath)"))
		#expect(members.contains("Pantry._sbjDeclaredProperties"))
		#expect(members.contains("Pantry.propertyNomenclature(for: \\Pantry.doubledQuantity)"))
		#expect(members.contains("Pantry._sbjDeclaredMethods"))
	}

	@Test
	func nonfinalClassCannotSatisfyInvariantRootMetadata() throws {
		let declaration: DeclSyntax = "@SBJStructure class Pantry {}"
		let type = try #require(declaration.as(ClassDeclSyntax.self))
		let attribute = try #require(type.attributes.first?.as(AttributeSyntax.self))
		#expect(throws: (any Error).self) {
			_ = try SBJStructureMacro.expansion(
				of: attribute,
				providingMembersOf: type,
				conformingTo: [],
				in: BasicMacroExpansionContext()
			)
		}
	}
}
