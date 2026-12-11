import Foundation
import SwiftUI
import Testing
import SBJStructure
@testable import SBJStructuredEditor

@SBJStructure
private enum BridgeSample: Codable {
    case plain
    case adjusted(amount: Int, enabled: Bool)
}

@MainActor
struct SBJAssociatedCaseBridgeTests {
    @Test func structuralEnumMetadataAdaptsToEditorCaseDescriptors() {
        let cases = BridgeSample.sbjStructuralEditorCases
        #expect(cases.map(\.name) == ["Plain", "Adjusted"])
        #expect(cases[1].associatedValues.map(\.name) == ["Amount", "Enabled"])
        #expect(cases[1].matches(.adjusted(amount: 2, enabled: true)))
        #expect(!cases[1].matches(.plain))
        #expect(cases[0].makeDefaultValue() != nil)
    }

    @Test func structuralEnumTraversesWithoutEditorMacroConformance() {
        let value = BridgeSample.adjusted(amount: 3, enabled: true)
        let nodes = SBJEditorValueTraversal.children(of: value, context: .root)
        #expect(nodes.count == 2)
        #expect(nodes.map(\.name) == ["Amount", "Enabled"])
    }
}

@SBJStructure
private struct BridgeParameters: Codable {
    var strength = 0.75
    var overlap = 64
}

@SBJStructure
private enum BridgeSelection: Codable {
    case noModel
    case configured(BridgeParameters)
}

@SBJStructure
private struct BridgeRoot: Codable {
    var selection: BridgeSelection = .noModel
}

extension SBJAssociatedCaseBridgeTests {
    @Test func rootEnumCanUseTheOrdinaryEditor() throws {
        var selection = BridgeSelection.noModel
        let binding = Binding(get: { selection }, set: { selection = $0 })
        let registry = SBJEditorRegistry()
        let presentation = SBJEditorPresentationModel()
        _ = SBJEditorView(value: binding, presentationModel: presentation, registry: registry, isolation: .valueSemantic)
        func rows() -> [SBJEditorTraversalNode] {
            sbjEditorRows(roots: SBJEditorValueTraversal.rootNodes(binding: binding, originalValue: nil, registry: registry, context: .root), presentationModel: presentation)
        }
        #expect(rows().count == 1)
        selection = try #require(BridgeSelection.sbjStructuralEditorCases[1].makeDefaultValue())
        #expect(rows().map(\.name) == ["BridgeSelection", "Value", "Strength", "Overlap"])
        selection = .noModel
        #expect(rows().count == 1)
    }

    @Test func nestedEnumOpensAndProjectsStructurePayload() throws {
        var model = BridgeRoot()
        let binding = Binding(get: { model }, set: { model = $0 })
        let registry = SBJEditorRegistry()
        let presentation = SBJEditorPresentationModel()
        func roots() -> [SBJEditorTraversalNode] {
            SBJEditorValueTraversal.rootNodes(binding: binding, originalValue: nil, registry: registry, context: .root)
        }
        let root = try #require(roots().first)
        #expect(sbjEditorRows(roots: roots(), presentationModel: presentation).map(\.name) == ["Selection"])
        model.selection = try #require(BridgeSelection.sbjStructuralEditorCases[1].makeDefaultValue())
        presentation.open(root.id)
        #expect(sbjEditorRows(roots: roots(), presentationModel: presentation).map(\.name) == ["Selection", "Value", "Strength", "Overlap"])
        // Previously projected nodes may survive a case switch during SwiftUI diffing.
        let stalePayload = try #require(roots().first?.children().first)
        model.selection = .noModel
        #expect(stalePayload.children().map(\.name) == ["Strength", "Overlap"])
        #expect(sbjEditorRows(roots: roots(), presentationModel: presentation).map(\.name) == ["Selection"])
    }
}
