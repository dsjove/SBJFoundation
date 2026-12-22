# Nomenclature, symbology, accessibility, and help

## Status and scope

`SBJNomenclature` is declaration-site user-facing vocabulary, not a model mutability policy and not a runtime accessibility value. `SBJSymbology`/`SBJSymbol` provide semantic imagery. Consumers (SwiftUI, the structured editor, reports, and HTML help) decide how the shared declarations are presented.

The refactor is designed to have **one authoritative definition for each concept**, not one universal label for unrelated actions that happen to share a verb. For example, removing an attachment and removing a section may warrant separate nomenclature entries. Static user-facing names and explanations belong in their owning module; selected values, filenames, validation failures, and state-dependent details remain at runtime.

## The canonical value

`SBJNomenclature` is defined in `SBJLocalization` and currently contains:

| Field | Role |
| --- | --- |
| `title: String` | Display name of the concept/action |
| `summary: String?` | Brief explanation; fallback accessibility hint |
| `details: String?` | Canonical longer explanation, including usage instructions |
| `aliases: [String]` | Alternate searchable names for semantic discovery |
| `symbol: SBJSymbol?` | Semantic symbol associated with the definition |
| `accessibilityLabel: String?` | Optional spoken-label override |
| `accessibilityHint: String?` | Optional spoken-hint override |
| `children: [String: SBJNomenclature]` | Subordinate semantic definitions |

There is **no `help` field**: `details` is the single source of longer-form help. There is **no** `.labeledSymbol` conversion property . The computed `.accessibility` returns `AccessibleItem(label: accessibilityLabel ?? title, hint: accessibilityHint ?? summary)`. It deliberately does not speak `details` as a default hint.

A representative declaration:

```swift
import SBJLocalization

let example = SBJNomenclature(
    title: "Restore attachment",
    summary: "Restores a previously removed attachment",
    details: "Returns the attachment to the editable collection.",
    symbol: /* domain SBJSymbol definition */ nil
)
```

The example does not prescribe a new symbol name. Reuse the owning package's `SBJSymbol` instead of introducing raw SF Symbol strings at individual call sites.

## Hierarchical nomenclature

Use `children` when one concept owns subordinate semantic definitions. For example,
a domain operation can describe its arguments without putting presentation strings
in a method signature:

```swift
let resolveAttack = SBJNomenclature(
    title: "Resolve Attack",
    summary: "Resolve an attack against the target.",
    children: [
        "attackRoll": .init(title: "Attack Roll", summary: "The total attack roll."),
        "damage": .init(title: "Damage", summary: "Damage on a successful attack.")
    ]
)
let damageMeaning = resolveAttack.children["damage"]
```

Children are recursive values keyed by exact, stable, nonlocalized identifiers.
The consumer decides what a child means; a structural method consumer can use
local Swift parameter names as keys. The dictionary defaults to empty, has no
presentation order, and does not imply invocation, validation, or mutability.
Child accessibility is resolved independently of the parent.

`mergingDefaults(from:)` combines both child dictionaries by key. Shared children
merge recursively using the same attribute-by-attribute rules as their parents;
unique children survive unchanged. An empty dictionary inherits default children,
not an instruction to remove them. `SBJNomenclatureResolver` applies this behavior
when a type supplies defaults. No automatic translation or locale lookup is
introduced: localized wording can be supplied by the owning application while
keys remain stable across locales.

## Stable keys and ownership

`SBJNomenclatureSet` is `@dynamicMemberLookup` and exposes `static var all: [String: SBJNomenclature]`. Swift UI callers use dot syntax, such as `SBJImageNomenclature.imageEnhancementReset`, rather than dictionary subscripts. The canonical dictionary keys (for example `image.enhancement.reset`) remain unchanged for help tags and localization. The dynamic member lookup normalizes punctuation and capitalization; it requires exactly one matching key and traps for missing or ambiguous names. Keep keys distinct after normalization. `all` remains available for help registration and enumeration. The keys are **stable, nonlocalized identifiers**, not titles or SF Symbol names. Declare them once in the owning feature/package. Shared concepts belong in shared sets such as `SBJCommonNomenclature`; distinct contextual actions belong to domain sets. Avoid duplicate literal keys: dictionary merging can silently override a previous entry.

When a UI needs an existing definition, reference the same set and key used by help. Do not copy its title, symbol, summary, or details to a separate label/accessible-item constant. Prefer direct nomenclature-aware controls, e.g. the provided `Label` initializer, over redundant conversion wrappers. A consumer may add runtime context (such as a field name or state) without altering the underlying definition.

Nomenclature describes meaning, not mutation permissions or executable invariants.

## Accessibility

Static identity and guidance originate from `SBJNomenclature.accessibility`. Apply the project's accessibility view modifier or nomenclature-aware control where suitable; preserve SwiftUI traits, values, dynamic hints, selection state, grouping, and interaction semantics in the view. Accessibility values must never be frozen into the declaration metadata. Not every plain-text runtime message needs a nomenclature definition.

## Localization

Current nomenclature fields contain `String` values. Stable IDs allow callers and HTML templates to remain independent of translated display wording, but a complete resource-backed locale resolver is still described as *future work* in the localization design documents. Do not claim the current implementation automatically translates these strings.


## Checks and integration limitations


## Authoring checklist

1. Search for a shared/domain definition before declaring a new concept.
2. Create one context-appropriate stable key with title, summary, canonical details, and semantic symbol as needed.
3. Use it directly in the control and for static accessibility defaults; add runtime values only at the view.
4. Check duplicate keys and applicable runtime accessibility behavior before a release.

## Resolved primary titles

`SBJNomenclature.resolvedTitle(_:fallback:)` chooses the nonempty declared title or the caller's supplied fallback. SBJLocalization does not own a structural key or address. The caller owns any readable structural fallback. Missing titles remain empty in the original descriptor; supplying a fallback for presentation does not mutate or invent nomenclature.

## Semantic type

`SBJNomenclature.semanticType` is the domain kind, independent of the contextual title. A type supplies its single-sourced defaults through `SBJNomenclatureProviding.nomenclature`; the default implementation permits a type to omit an explicit descriptor. `SBJNomenclatureResolver.resolve(_:for:)` merges explicit property attributes over explicit type attributes and derives a readable nominal type name for missing semantic type on participating types. Unannotated primitives do not acquire invented meaning. Optional wrappers inherit owned meaning; array, dictionary-value and set wrappers inherit owned meaning without replacing the owning property's title or explicit accessibility overrides with the member's. Explicit domain labels override generated labels.

## Independent dimensions of a shared definition

`SBJNomenclature` is not simply a translation string or a label registry. A declaration has an identity (`semanticType` where explicitly supplied, separate from its resolved title) and independently authored facets: title, summary, details, aliases, symbol, accessibility label/hint and children keyed by stable identifiers. The consumers of a declaration need not use every facet. For example, the character sheet might display HP, a report might use the longer explanation, the assistant may discover “health” through aliases, and an accessible control may announce Current hit points. These are complementary expressions of one field rather than competing definitions. The canonical description must distinguish current HP from maximum HP; an additional alias must not change that distinction.

| Dimension | Decision / ownership |
| --- | --- |
| Domain meaning and semantic identity | Domain owner, stable across contextual title choices. |
| View use and space | UI chooses presentation, not the definition of the value. |
| Accessibility | Declaration label/hint plus value and role supplied by the appropriate runtime and UI layers. |
| Model discovery | Aliases are operational vocabulary, not spoken accessibility overrides. |
| Language, locale and grammar | Application-authored localization and typed formatting; richer contextual resolution is planned. |
| Vendor, publisher and document | Sparse vocabulary overrides are a design direction, not a universally implemented provider chain. |

Today `mergingDefaults(from:)` fills absent attributes independently; nonempty property aliases replace the default alias list rather than unioning it, and children merge recursively by stable key. Many-valued ownership inherits the element meaning without inheriting its title or accessibility label/hint. The contextual label describes the possession, not each member.

Adding a new dimension should not require rewriting existing consumer contracts or moving the source of meaning into a separate catalog owned by that consumer. Keep orthogonal choices distinct: an accessible label is not necessarily the compact visual label; a translation is not a vendor override; instance values do not belong in a declaration. `SBJNomenclature.accessibility` resolves explicit overrides, then title and summary (not details). Runtime `accessibilityValue` belongs to `SBJTextPresentable`. A fallback should not fabricate a missing value. Actual view traits, focus and actions remain UI concerns.

A single source is an ownership discipline, not an assertion that all information must live in one struct or that all translations resolve automatically. The proposed resolution context and precedence questions remain in [Future architecture](FutureArchitecture.md).
