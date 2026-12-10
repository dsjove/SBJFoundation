# Public interfaces

`SBJLocalization` supplies user-facing presentation metadata and vocabulary: readable labels and descriptions, semantic symbols, accessibility metadata, and text presentation conventions. Other packages use these definitions without depending on a particular screen or editor.

## Getting started

Use `SBJNomenclature` to describe the meaning of a property and provide accessible defaults:

```swift
import SBJLocalization

let info = SBJNomenclature(
    title: "Attunement",
    summary: "Current attunement state"
)
let accessibility = info.accessibility
// label: "Attunement"; hint: "Current attunement state"
```

`accessibilityLabel` and `accessibilityHint` override those defaults when supplied. Longer `details` text is not automatically spoken as the accessibility hint. Adopt `SBJTextPresentable` for model-specific readable text; use `SBJSymbology` and `SBJSymbol` for semantic icons rather than hard-wiring glyph names throughout UI code.


Use `children` to group subordinate nomenclature under stable identifiers. Default resolution recursively merges children without changing either input. See [hierarchical nomenclature](NomenclatureIntegration.md#hierarchical-nomenclature).

See [Domain meaning](DomainMeaning.md), [Nomenclature integration](NomenclatureIntegration.md), [General utilities](Utilities.md), and [Future Architecture](FutureArchitecture.md).

