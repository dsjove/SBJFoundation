import Foundation
import Testing
@testable import SBJStructuredEditor
import SBJUIVocabulary

struct SBJEditorBehaviorTests {

    @MainActor
    @Test func recipeStructuralFieldsAreProjectedForEditing() {
        let fields = SBJStructuralFieldProjection.fields(of: SBJStructureSampleModel.self)
        #expect(fields.contains { $0.metadata.sourceName == "name" })
        #expect(fields.contains { $0.metadata.sourceName == "ingredients" })
        #expect(fields.contains { $0.metadata.sourceName == "cookingStages" })
    }
}
