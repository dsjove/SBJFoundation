# General utilities

The lowest-level package also owns dependency-free helpers shared by higher-level packages.

- `Dictionary.sbjReplaceKey(_:with:)` changes a key without overwriting another entry. Returns false for missing or colliding keys; preserves optional nil values. An existing key renamed to itself succeeds.
- `Collection.second` returns the second element or nil, without requiring integer indices or counting the entire collection.
- `FixedWidthInteger.singleBitValue` returns the original value if its bit pattern has exactly one set bit, otherwise nil. Signed minimum values are valid one-bit patterns; the implementation does not subtract from the minimum integer.
- `Data.isZero` is true for empty or all-zero data. `String.sbjHexData()` parses complete hexadecimal bytes, `sbjHexToData()` is its optional convenience, and `Data.sbjHexFormat(bytesPerRow:indent:)` renders editable hexadecimal text.

## Collection operations

`Set.sbjReplace(_:with:)` rejects missing source members and collisions without changing the set. `Array.firstOutOfOrderIndex(direction:)` identifies the first element out of order, or returns nil. `Set.sortedForPresentation(direction:)` and `Dictionary.sortedForPresentation(direction:)` return arrays without mutating the original collection. For comparable keys and values, `Dictionary.sortedForPresentation(direction:by:)` also supports sorting by value, with a key tie-breaker in the requested direction. `SBJSortDirection` and `SBJDictionarySortBy` describe ordering.

```swift
import SBJLocalization

var names: Set<String> = ["A", "B"]
names.sbjReplace("A", with: "C") // true
names.sbjReplace("C", with: "B") // false; no collision loss
let ordered = names.sortedForPresentation(direction: .ascending)
```

## Parsing and presentation

- `UUID.sbjZero` and `sbjIsZero` provide the zero sentinel; `String.sbjUUID` parses canonical, compact or brace-wrapped UUID text.
- `String.replacingOccurrences(using:)` expands literal tokens once, preferring longer matches and preserving identifier boundaries. Replacement values are inserted verbatim, not expanded recursively.
- `NumberFormatter.sbjEditing(locale:integral:)` constructs an editing formatter; `sbjDecimal(from:)`, `sbjInteger(from:as:)` and `sbjString(from:)` parse and format typed values for editing. An unsuccessful parse returns nil.
- `sbjCaseIterableOptions(for:)` discovers cases of a runtime type when supported; returns nil when cases cannot be recovered as the requested type.
- `sbjPredicated(_:search:)` provides normalized text matching. `String.appendingNumber(_:)` remains a general string helper in this package.
- `Double.clamped(to:)` clamps to a closed range. Where CoreGraphics is available, `CGRect.isApproximatelyEqual(to:tolerance:)` compares minimum coordinates and dimensions within the supplied tolerance.
- On UIKit platforms, `UIImage.init?(data: Data?)` accepts optional image bytes and returns nil if absent or undecodable.
