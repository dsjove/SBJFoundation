#if DEBUG
import Foundation
import Testing
import SBJLocalization
@testable import SBJStructure

struct SBJStructureSampleMethodTests {
    @Test func methodMetadataReusesNomenclatureAndActualSwiftTypes() throws {
        let methods = SBJStructureSampleModel.sbjMethods
        let scale = try #require(methods.first { $0.definition.sourceName == "scaleRecipe" }).definition
        #expect(scale.displayName == "Scale recipe")
        #expect(scale.aliases == ["resize recipe"])
        #expect(scale.nomenclature == SBJStructureSampleModel.scaleRecipeNomenclature)
        #expect(scale.isMutating && scale.isThrowing)
        #expect(ObjectIdentifier(scale.returnType) == ObjectIdentifier(Int.self))
        #expect(scale.parameters.count == 1)
        #expect(ObjectIdentifier(scale.parameters[0].valueType) == ObjectIdentifier(Int.self))
        #expect(scale.parameters[0].name == "count")
        #expect(scale.parameters[0].label == "toServings")
        #expect(scale.parameters[0].displayName == "Target servings")
        #expect(scale.parameters[0].nomenclature == scale.nomenclature.children["count"])
        #expect(scale.visibility == .publicAccess)
        #expect(SBJStructureSampleModel.sbjProperties.allSatisfy { $0.sourceName != "scaleRecipe" })
        #expect(SBJStructureSampleModel.propertyMetadata(for: \.servings)?.info == SBJStructureSampleModel.servingsNomenclature)
        #expect(methods.contains { $0.definition.sourceName == "projectedCookingTime" })
        let ingredient = try #require(SBJStructureSampleIngredient.sbjMethods.first { $0.definition.sourceName == "scaleQuantity" }).definition
        #expect(ingredient.displayName == "Scale ingredient quantity")
        #expect(ingredient.parameters.first?.displayName == "Scale factor")
    }

    @Test func typedInvocationChangesMultiplePropertiesOnReturnedReceiver() throws {
        let original = SBJStructureSampleModel()
        let scale = try #require(SBJStructureSampleModel.sbjMethods.first { $0.definition.sourceName == "scaleRecipe" })
        let arguments = try scale.definition.decodeArguments(fromJSON: Data("[8]".utf8))
        let result = try scale.invoking(on: original, arguments: arguments)
        #expect(result.receiver.servings == 8)
        #expect(result.value as? Int == 8)
        #expect(result.receiver.ingredients[0].quantity == original.ingredients[0].quantity * 2)
        #expect(original.servings == 4)
        #expect(original.ingredients[0].quantity == 2)
        #expect(throws: SBJMethodInvocationError.invalidArgument(index: 0)) {
            try scale.invoking(on: original, arguments: ["8"])
        }
        #expect(throws: SBJMethodInvocationError.argumentCount(expected: 1, actual: 0)) {
            try scale.invoking(on: original, arguments: [])
        }
        #expect(throws: SBJStructureSampleOperationError.invalidServings) {
            try scale.invoking(on: original, arguments: [0])
        }
        #expect(original.servings == 4)
    }

    @Test func optionalReturnsMultipleArgumentsAndDefaultsAreTyped() throws {
        let original = SBJStructureSampleModel()
        let method = try #require(SBJStructureSampleModel.sbjMethods.first { $0.definition.sourceName == "projectedPreparationMinutes" })
        #expect(!method.definition.isMutating && !method.definition.isThrowing)
        #expect(ObjectIdentifier(method.definition.returnType) == ObjectIdentifier(Optional<Int>.self))
        #expect(method.definition.parameters.map(\.hasDefault) == [false, true])
        #expect(method.definition.parameters.last?.defaultExpression == "false")
        let args = try method.definition.decodeArguments(fromJSON: Data("[3,false]".utf8))
        let projected = try method.invoking(on: original, arguments: args)
        #expect((projected.value as? Int) == 60)
        #expect(projected.receiver.sbjStructuralEquals(original))
        let missing = try method.invoking(on: original, arguments: [0, true])
        let typed = try #require(missing.value as? Int?)
        #expect(typed == nil)
        #expect(throws: SBJMethodInvocationError.argumentCount(expected: 2, actual: 1)) {
            try method.invoking(on: original, arguments: [3])
        }
        let extensionMethod = try #require(SBJStructureSampleModel.sbjMethods.first { $0.definition.sourceName == "projectedCookingTime" })
        #expect(extensionMethod.definition.displayName == "Projected cooking time")
        #expect(try extensionMethod.invoking(on: original, arguments: [2]).value as? Int == 70)
    }

    @Test func methodCatalogResolvesLiveMembersWithoutInventingPropertyPaths() throws {
        let original = SBJStructureSampleModel()
        let catalog = SBJStructuralSemanticCatalog(type: SBJStructureSampleModel.self)
        let owner: [SBJStructuralSemanticStep] = [.property("pantryByID"), .member, .dictionaryValue]
        let method = try #require(catalog.methods(at: owner).first { $0.definition.sourceName == "scaleQuantity" })
        #expect(method.vocabulary.contains("adjust quantity"))
        #expect(method.isReceiverWritable)
        #expect(catalog.declarations.allSatisfy { $0.sourceName != "scaleQuantity" })
        #expect(throws: SBJMethodInvocationError.ambiguousReceiver) {
            try catalog.invoking(method: method, in: original, arguments: [Decimal(3)]) { $0.semanticKey == "Olive oil" }
        }
        let changed = try catalog.invoking(method: method, in: original, arguments: [Decimal(3)]) { $0.dictionaryKey as? String == "stock-002" }
        #expect(changed.receiver.pantryByID["stock-002"]?.quantity == 6)
        #expect(changed.receiver.pantryByID["stock-001"]?.quantity == 1)
        #expect(original.pantryByID["stock-002"]?.quantity == 2)
        let absentOwner: [SBJStructuralSemanticStep] = [.property("optionalGarnish"), .optionalMember]
        let absent = try #require(catalog.methods(at: absentOwner).first { $0.definition.sourceName == "scaleQuantity" })
        #expect(throws: SBJMethodInvocationError.missingReceiver) {
            try catalog.invoking(method: absent, in: original, arguments: [Decimal(2)])
        }
    }

    @Test func enumMethodsAndNestedInvariantValidation() throws {
        let method = try #require(SBJStructureSampleCookingInstruction.sbjMethods.first { $0.definition.sourceName == "isOvenInstruction" })
        #expect(method.definition.displayName == "Uses an oven")
        #expect(SBJStructureSampleCookingInstruction.sbjCaseNomenclature(for: "isOvenInstruction") == nil)
        #expect(try method.invoking(on: .adjustTemperature(1), arguments: []).value as? Bool == false)
        #expect(try method.invoking(on: .oven(temperature: 220, convection: true, explanation: "Roast"), arguments: []).value as? Bool == true)
        let ingredient = SBJStructureSampleIngredient(name: "Olive oil", quantity: 1500)
        let scale = try #require(SBJStructureSampleIngredient.sbjMethods.first { $0.definition.sourceName == "scaleQuantity" })
        #expect(throws: SBJValidationError.self) {
            try scale.invoking(on: ingredient, arguments: [Decimal(2)])
        }
        #expect(ingredient.quantity == 1500)
    }
}
#endif
