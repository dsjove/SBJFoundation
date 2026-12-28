# Data annotations and value semantics

The `@SBJStructure` and property metadata annotations are declared in SBJStructure. Presentation annotations are declared in SBJStructure; UIVocabulary and StructuredEditor consume their configuration values.

# Annotation reference

## `@SBJStructure`

Attaches structural metadata generation to a Swift struct, enum or final class.

For structs and final classes:

- accessible instance stored and computed properties share one metadata definition;
- `private` and `fileprivate` properties are not published;
- `@SBJExclude` removes a property from that definition, not stored-state comparison;
- `@SBJFieldPresentation(exclude: true)` hides a property from Editor and AI while preserving Report metadata;
- `@SBJFieldPresentation(excludeFrom: .editor)` omits a separate editor occurrence only. The property remains in the canonical definition, with its existing access, constraints, and nomenclature. AI and Report can still discover it;
- immutable and read-only properties remain discoverable but have no writable capability;
- Codable and CodingKeys are independent of discovery.

For reference-specific behavior, see [reference models](StructuralModelGuide.md#reference-models).

For enums, associated-value case metadata is generated for recursive editing and source export.

## `@SBJString` and `@SBJStringPresentation`

`@SBJString` describes String constraints. `@SBJStringPresentation` independently describes text presentation.

```swift
@SBJString(minLength: 1, maxLength: 40)
@SBJStringPresentation(.singleLine)
var name: String

@SBJString(maxLength: 2_000)
@SBJStringPresentation(.multiline)
var notes: String
```

Parameters:

- `.singleLine` / `.multiline`
- `minLength`
- `maxLength`

## `@SBJInteger`

Adds an inclusive integer lower bound, upper bound, or both.

```swift
@SBJInteger(range: 1...24)
var servings: Int

@SBJInteger(min: 0)
var experience: Int
```

## `@SBJNumber`

Adds an inclusive numeric lower bound, upper bound, or both.

```swift
@SBJNumber(range: 0...1)
var opacity: Double

@SBJNumber(min: 0)
var scale: Double
```

Non-finite values fail generated range/minimum validation.

## `@SBJOptional`

Adds an optional presence requirement.

```swift
@SBJOptional(required: true)
var owner: Owner?
```

The requirement is checked only during explicit validation.

## `@SBJArray`

Adds array constraints and usage hints.

```swift
@SBJArray(minCount: 1, maxCount: 10, uniqueBy: \RecipeIngredient.id)
@SBJArrayPresentation(reorderable: true)
@SBJArray(elementName: \RecipeIngredient.name)
var ingredients: [RecipeIngredient]
```

Parameters:

- `@SBJArrayPresentation(reorderable:)` — whether an editor may expose stored-order changes.
- `elementName` — element key path used for human-readable item presentation.
- `minCount`
- `maxCount`
- `unique` — requires Hashable elements to be unique.
- `uniqueBy` — uniqueness by a Hashable element key path and a natural stable identity source for editor collection items.

`unique` and `uniqueBy` are mutually exclusive. Arrays always preserve stored order; Presentation reordering does not imply sorting.

## `@SBJSet`

Adds Set count constraints and item-title metadata.

```swift
@SBJSet(minCount: 1, maxCount: 20)
@SBJSet(elementName: \Proficiency.name)
var proficiencies: Set<Proficiency>
```

Sets have no stored positional ordering and do not offer reordering controls. `@SBJSetPresentation(sort:)` can request ascending or descending display sorting, but sorted editor-row integration remains outstanding.

## `@SBJDictionary`

Adds dictionary entry-count constraints and optional typed key/value rule arrays; these are tested only by explicit invariant invocation.

```swift
@SBJDictionary(minCount: 0, maxCount: 20)
var modifiers: [String: Int]
```

The editor does not edit existing keys directly; insertion requires a typed `keyGenerator` and rejects collisions. `@SBJDictionaryPresentation` also configures key/value labels, insert/remove controls, and optional sort direction/target; presentation sorting is not yet integrated into StructuredEditor rows.

## `@SBJDate`

Adds a `Date` range invariant.

```swift
@SBJDate(range: earliestAllowed...latestAllowed)
var modified: Date
```

A plain `Date` already receives the built-in date editor. The range is validation metadata, not a `DatePicker` input restriction.

## `@SBJURL`

Adds broad URL-kind constraints.

```swift
@SBJURL(allowed: [.file])
var sourceFile: URL

@SBJURL(allowed: [.network])
var serviceURL: URL
```

`.file` accepts file URLs. `.network` accepts absolute non-file URLs with a scheme. Relative URLs belong to neither category.

A plain URL needs no annotation and still receives the built-in URL editor.

## `@SBJUUID`

Adds a nonzero UUID constraint.

```swift
@SBJUUID(nonzero: true)
var identifier: UUID
```

The stock editor accepts canonical, compact, and brace-wrapped UUID text, normalizes valid input, and provides UUID generation whether or not the annotation is present.

## `@SBJData`

Adds Data byte-count constraints.

```swift
@SBJData(min: 16, max: 64, modulo: 16)
var payload: Data
```

Parameters operate on bytes:

- `min`
- `max`
- `modulo`

The built-in editor presents Data as multiline hexadecimal and does not mutate the model while textual input is incomplete or invalid.

## `@SBJColorPresentation`

Adds presentation information to `CodableColor`.

```swift
@SBJColorPresentation(alpha: false)
var accent: CodableColor
```

A plain `CodableColor` already uses the built-in color editor. `alpha: false` tells consumers to treat the value as RGB-only.

## `@SBJDesignatedInit`

Marks the initializer used as the source-of-truth reconstruction path for Swift source export. See [Swift source encoding](SwiftSourceEncoding.md).

---

# Unannotated built-in values

Unannotated coded values are the normal case. Built-in scalar editing currently includes:

- `String`
- `Bool`
- signed and unsigned fixed-width integers
- `Float`
- `Double`
- `CGFloat`
- `Decimal`
- `Date`
- `URL`
- `UUID`
- `Data`
- `CodableColor`

`CodableFont` is itself an `@SBJStructure` model and additionally receives specialized font-family editing. It stores family/system font choice, point size, weight, italic state, and width, and can realize cached or uncached platform fonts through `CodableFontCache`.

Known value types use their ordinary `Equatable` behavior as structural leaves where appropriate.

---

# Reusable value utilities

Operations used by the stock editor are public when they are useful independently of the editor.

## Hexadecimal Data

```swift
let text = data.sbjHexFormat(bytesPerRow: 16)
let parsed = try text.sbjHexData()
```

SBJLocalization provides these hexadecimal and Data helpers: `Data` provides `sbjHexDescription`, `sbjHexFormat(...)`, and `isZero`. `String` provides throwing `sbjHexData()` and optional `sbjHexToData()` parsing.

## URL and UUID parsing

```swift
let url = " https://example.com ".sbjURL
let uuid = "550E8400E29B41D4A716446655440000".sbjUUID
```

`sbjURL` belongs to SBJFileResources and `sbjUUID` to SBJLocalization. Import the corresponding modules.

## Safe collection mutation

```swift
var names: Set = ["one", "two"]
names.sbjReplace("one", with: "three")

var values = ["one": 1, "two": 2]
values.sbjReplaceKey("one", with: "three")
```

Both operations reject collisions and leave the collection unchanged on failure.

## Codable copying and encoded comparison

```swift
let snapshot = try edited.sbjCodableCopy()
let encodedDifference = try edited.sbjEncodedIsDifferent(from: original)
```

Both operations propagate coding errors. A Codable copy reconstructs the encoded representation; callers must establish isolation for mutable references.

---

# Public API organization

SBJStructure favors APIs that are discoverable from the value they operate on. General operations on `Data`, `String`, collections, and Codable values are public `sbj`-prefixed extensions.

Namespace/service types remain where there is no natural primary receiver or where the operation represents a service family:

- `SBJInvariantCheck` — explicit invariant evaluation.
- `SBJContentCheck` — recursive content inspection.
- `SBJStructuralCompare` — generic structural-equivalence dispatch.
- `SBJStructureDiagnostics` — UI-independent model diagnostics.
- `SBJDefaultValue` — type-erased context-free creation.
- `SBJSwiftEncoder` — Swift source reconstruction.

---

# What the framework intentionally does not do

SBJStructure does not:

- wrap annotated stored properties;
- validate on every assignment;
- force a throwing or failable initialization policy;
- treat `Equatable` as structural persistence equality for generated structures;
- treat `.isEmpty` as universal content semantics;
- require a parallel builder/schema declaration;
- require the generic editor to use the structural model;
- require a particular scrolling/container UI;
- make editor-only computed properties part of persistence automatically;
- turn validation constraints into input restrictions.

Those omissions are design decisions, not missing enforcement.

---

# Package requirements

The current package uses Swift tools 6.4 and declares:

- iOS 17+
- watchOS 10+
- macOS 14+, Mac Catalyst 17+, tvOS 17+, visionOS 1+

The SwiftUI editor is `@MainActor` where appropriate; structural metadata and model operations remain usable independently of SwiftUI.



## Content semantics

`hasContent` represents meaningful user-facing content, not whether a scalar is nonzero
or truthy. Strings and collections aggregate their contents; optionals are empty
when `nil` and otherwise follow their wrapped value; structured models aggregate their user-facing stored and computed members;
plain enum cases and scalar values always have content; associated-value enum
cases aggregate their associated values. Explicit `HasContentCheckable` behavior
takes precedence over these defaults. Dictionary values, rather than just the
presence of keys, determine dictionary content.

## Reusable type documentation

`SBJNomenclatureProviding.nomenclature` supplies defaults to properties
whose declared value type adopts the protocol. `SBJNomenclature` resolves each
missing attribute independently; declarations remain immutable and explicit
property annotations take priority. `Optional<Wrapped>` forwards the wrapped
provider. This is independent of validation rules and presentation annotations.

Accessibility information is not automatically printed in the structured report PDF.

## Numeric and string constraints

`@SBJInteger(max:)` and `@SBJNumber(max:)` constrain inclusive upper bounds. Existing `range:` and `min:` forms remain available. The combined `min:max:` overload emits the same single canonical rule as `range:`. Numeric rule metadata stores only `min` and `max`; the range initializer supplies both bounds.

`@SBJString(allowedValues: ["A", "B"], pattern: "[A-Z]")` applies both constraints to the normalized string after declared trimming. Patterns use ICU syntax and must match the full string. 
