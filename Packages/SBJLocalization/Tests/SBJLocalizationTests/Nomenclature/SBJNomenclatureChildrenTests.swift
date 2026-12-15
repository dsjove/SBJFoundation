import Testing
@testable import SBJLocalization

private struct NestedMeaning: SBJNomenclatureProviding {
    static let nomenclature = SBJNomenclature(title: "Operation", children: [
        "amount": .init(title: "Amount", summary: "Default amount", children: [
            "unit": .init(title: "Unit", details: "Default units")
        ]),
        "other": .init(title: "Other")
    ])
}

struct SBJNomenclatureChildrenTests {
    @Test func childrenDefaultToEmptyAndUseExactKeys() {
        #expect(SBJNomenclature().children.isEmpty)
        let info = SBJNomenclature(children: ["amount": .init(title: "Amount"), "Amount": .init(title: "Different")])
        #expect(info.children["amount"]?.title == "Amount")
        #expect(info.children["Amount"]?.title == "Different")
        #expect(info.children["AMOUNT"] == nil)
    }

    @Test func mergingRecursivelyPreservesSpecificAndDefaultChildren() {
        let specific = SBJNomenclature(children: [
            "amount": .init(summary: "Specific amount", children: [
                "unit": .init(title: "Specific unit"),
                "scale": .init(title: "Scale")
            ]),
            "extra": .init(title: "Extra")
        ])
        let result = SBJNomenclatureResolver.resolve(specific, for: NestedMeaning?.self)
        #expect(result?.title == "Operation")
        #expect(result?.children["amount"]?.title == "Amount")
        #expect(result?.children["amount"]?.summary == "Specific amount")
        #expect(result?.children["amount"]?.children["unit"]?.title == "Specific unit")
        #expect(result?.children["amount"]?.children["unit"]?.details == "Default units")
        #expect(result?.children["amount"]?.children["scale"]?.title == "Scale")
        #expect(result?.children["other"]?.title == "Other")
        #expect(result?.children["extra"]?.title == "Extra")
        #expect(specific.children["other"] == nil)
        #expect(NestedMeaning.nomenclature.children["extra"] == nil)
    }

    @Test func absentChildrenInheritAndEqualityIncludesDescendants() {
        let defaults = NestedMeaning.nomenclature
        #expect(SBJNomenclature().mergingDefaults(from: defaults) == defaults)
        let resolved = SBJNomenclatureResolver.resolve(nil, for: NestedMeaning.self)
        #expect(resolved == defaults.mergingDefaults(from: .init(semanticType: "Nested Meaning")))
        let changed = SBJNomenclature(children: ["amount": .init(children: ["unit": .init(details: "Changed")])])
        #expect(changed.mergingDefaults(from: defaults) != defaults)
        #expect(SBJNomenclatureResolver.resolve(changed, for: Int.self) == changed)
    }

    @Test func childrenDoNotChangeParentAccessibility() {
        let info = SBJNomenclature(title: "Action", children: ["amount": .init(title: "Amount", summary: "Child hint")])
        #expect(info.accessibility == AccessibleItem(label: "Action"))
        #expect(info.children["amount"]?.accessibility == AccessibleItem(label: "Amount", hint: "Child hint"))
    }
}
