#if DEBUG && canImport(Playgrounds)
import Playgrounds
import SBJStructure
import SBJStructuredAI

// Use the same fixture as the recipe transaction and live evaluation tests.
#Playground {
    let recipe = SBJStructureSampleModel()
    let encoding = SBJJSONSchemaStructuralEncoding()

    do {
        let snapshot = try SBJSemanticReadSnapshot(instance: recipe)
        print(encoding.encodeDocument(snapshot))
        print(encoding.encodeKeyPaths(snapshot))
        print(encoding.completeInstructions(
            domain: "The business domain is recipe management.",
            documentName: "Recipe",
            snapshot: snapshot
        ))
    } catch {
        print(error)
    }
}
#endif
