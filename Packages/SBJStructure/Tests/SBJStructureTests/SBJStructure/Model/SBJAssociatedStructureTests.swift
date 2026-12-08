import Foundation
import Testing
import SBJLocalization
@testable import SBJStructure

@SBJStructure
private struct EnumParameters: Codable {
    @SBJInteger(range: 0...10)
    var amount = 3
    var resource: SBJReferencedContentID? = nil
}

@SBJStructure
private enum EnumSelection: Codable, CustomReflectable {
    case none
    case configured(EnumParameters)
    case labeled(parameters: EnumParameters, enabled: Bool = true)
    case containers([EnumParameters], note: String?, values: [String: Int], tags: Set<String>)

    // Deliberately not a reflection of stored state: structural operations must
    // use the generated descriptors, not the type's presentation mirror.
    var customMirror: Mirror { Mirror(reflecting: "not the enum payload") }
}

@SBJStructure
private struct EnumRoot: Codable {
    var selection: EnumSelection = .none
}

@SBJStructure
private indirect enum RecursiveSelection: Codable {
    case nested(RecursiveSelection)
    case end
}

struct SBJAssociatedStructureTests {
    @Test func creationUsesDeclaredDefaultsAndStandardContainers() throws {
        let cases = EnumSelection.sbjAssociatedCases
        #expect(cases.map(\.sourceName) == ["none", "configured", "labeled", "containers"])
        #expect(cases[0].associatedValues.isEmpty)
        let selected = try #require(cases[1].makeDefaultValue())
        guard case .configured(let parameters) = selected else { Issue.record("Wrong case"); return }
        #expect(parameters.amount == 3)
        let labeled = try #require(cases[2].makeDefaultValue())
        guard case .labeled(let value, let enabled) = labeled else { Issue.record("Wrong case"); return }
        #expect(value.amount == 3)
        #expect(enabled)
        #expect(cases[2].associatedValues.map(\.constructorLabel) == ["parameters", "enabled"])
        let collections = try #require(cases[3].makeDefaultValue())
        guard case .containers(let items, let note, let values, let tags) = collections else { Issue.record("Wrong case"); return }
        #expect(items.isEmpty && note == nil && values.isEmpty && tags.isEmpty)
    }

    @Test func recursiveDefaultConstructionTerminates() {
        #expect(SBJDefaultValue.value(for: RecursiveSelection.self) != nil)
    }

    @Test func activePayloadTraversalAndMutationUseSameLocations() throws {
        let initial = EnumRoot(selection: .configured(.init()))
        let field = try #require(SBJStructuralTraversal.descendants(in: initial).first { $0.identityPath.last == "property:amount" })
        #expect(field.locationPath == ["field:0", "case:configured", "associated:0", "field:0"])
        #expect(field.isWritableProperty)
        let edited = try SBJStructuralMutation.replacing(initial, at: field.locationPath[...], with: 8)
        guard case .configured(let parameters) = edited.selection else { Issue.record("Wrong case"); return }
        #expect(parameters.amount == 8)
        #expect(throws: SBJStructuralMutationError.invalidLocation) {
            try SBJStructuralMutation.replacing(EnumRoot(), at: field.locationPath[...], with: 8)
        }
        let direct = SBJStructuralTraversal.descendants(in: initial.selection)
        #expect(direct.contains { $0.locationPath == ["case:configured", "associated:0", "field:0"] })
        #expect(SBJStructuralTraversal.descendants(in: EnumSelection.none).isEmpty)
    }

    @Test func contentSearchResourceAndExportIgnoreCustomMirror() {
        let selected = EnumSelection.configured(.init(amount: 7, resource: .init("archive")))
        #expect(selected.hasContent)
        #expect(sbjPredicated(selected, search: "amount"))
        #expect(!sbjPredicated(selected, search: "not the enum payload"))
        #expect(SBJReferencedContentTraversal.occurrences(in: selected).map(\.path) == ["configured.resource"])
        #expect(SBJReferencedContentTraversal.occurrences(in: selected).map(\.id) == [.init("archive")])
        let expression = SBJSwiftEncoder().expression(for: EnumSelection.labeled(parameters: .init(), enabled: true))
        #expect(expression.contains(".labeled("))
        #expect(expression.contains("parameters:"))
        #expect(expression.contains("enabled: true"))
        #expect(!expression.contains("not the enum payload"))
    }

    @Test func invariantTraversesActivePayload() {
        let value = EnumRoot(selection: .configured(.init(amount: 99)))
        let error = SBJInvariantCheck.validationError(value, at: .root)
        #expect(error != nil)
        #expect(error?.keyPath.description.contains("Amount") == true)
        #expect(error?.keyPath.debugDescription.contains("configured[0]") == true)
    }
}
