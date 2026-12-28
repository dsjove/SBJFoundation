# Structure metadata and annotation contracts

The structural `@SBJStructure` declaration generates a canonical definition of accessible stored and computed properties and `_nomenclature(for:)` for metadata declared inside the type. Codable is not a prerequisite. `@SBJStructureExtension` contributes accessible computed members to the same definition and generates the public `propertyNomenclature(for:)` dispatch and `_extensionNomenclature(for:)` fallback. If an extension defines a custom static `propertyNomenclature(for:)`, it should call `_extensionNomenclature(for:)` for properties it does not override. `SBJMutableProperty` is a typed writable capability derived from `SBJPropertyMetadata`, not a separate declaration catalog.

`@SBJNomenclatureEnum` is a separate extension annotation for enum-case documentation. Enum cases are not key-path targets; use `sbjCaseNomenclature(for:)`. Plain enums do not automatically conform to `SBJStructuredEnum`.

`@SBJDesignatedInit` records the initializer's argument order, external labels, defaults, and simple direct self-property assignments in `sbjSwiftInitializerParameters`. The representation is intended for Swift-source construction, not default-value synthesis. Complex expressions assigned to stored properties are not inferred as parameter mappings.

Final classes use concrete-root key paths rather than covariant class Self in invariant generic positions. Their property descriptors, comparison, validation and initializer metadata otherwise follow the same structural contracts. See [reference models](StructuralModelGuide.md#reference-models).

## Property assignment and reference ownership

`SBJPropertyMetadata.access` describes the declared local access restriction.
`SBJPropertyMetadata.assignment` is the effective local Swift assignment
capability, derived from the actual typed key path and that restriction. No
extra annotation is required and an inaccessible setter never becomes public.

| Assignment | Owner replaceable | Owner not replaceable |
| --- | --- | --- |
| `readOnly` (no permitted setter) | No | No |
| `valueWritable` (`WritableKeyPath`) | Yes | No |
| `referenceWritable` (`ReferenceWritableKeyPath`) | Yes | Yes |

`SBJPropertyAssignment.canAssign(ownerWritable:)` is the shared composition
rule. A `let` or getter-only link to a class cannot be replaced, but a permitted
reference-writable member of the class can be assigned. Optional, collection
and associated-value slots inherit the ability to replace the containing value;
a later reference-writable key path can establish a separate writable location.
The same rule applies to an overlay's designated write key path. Its type-level
`writeAssignment` is separate from the assignment capability of the owning
occurrence. Traversal options still control which declarations are discovered.

`SBJStructuralMutation` propagates either a replacement that requires writeback
or a completed reference mutation that does not. It never calls ancestor setters
merely to return an already-mutated reference. Local mutation is not an isolation
guarantee: detached transactions must still isolate every mutable reference and
live transactions must still precheck and authorize the actual owner.

## Regression checks

- Extension-provided property information appears in `propertyNomenclature(for:)` and `sbjProperties[].info`.
- Custom public metadata lookup can override selected properties and forward all others.
- Enum extension metadata resolves by case name and returns nil for unknown cases.
- Designated initializer metadata handles argument labels, defaults, and multiline direct assignments.

These tests must be run with the package's specified Swift 6.4 toolchain and Apple platform SDKs.

## Atomic structural values

`@SBJStructure(atomic: true)` declares the type-level default through `SBJAtomicStructuralValue`. Scalars default to atomic; structures and collections default to nonatomic. Optional values inherit the wrapped default. `@SBJFieldPresentation(atomic: true/false)` overrides the default for a property occurrence; omission inherits. `SBJStructuralType.isAtomic(_:override:)` resolves the effective classification. Atomicity describes compact presentation and possession traversal, not structural access or comparison. A [property overlay](SemanticDesign.md#property-overlays) describes logical value access, not atomicity, and does not change this classification. `SBJStructuralTraversal.descendants` traverses structural composition by default; add `.semanticPossession` to traversal options to stop at effective atomic boundaries. `SBJStructuralSummary.summary(of:)` uses `SBJTextPresentable.summary` when available and otherwise supplies a bounded, nonrecursive description (optional presence, collection count, declared name, case or type). Summary is independent of interaction scope.

Collection nomenclature is independent of structural properties. `SBJCollectionItemIdentification.hasDeclaredName(_:)` checks for an actual user-facing `name` property regardless of content; `declaredName(for:)` reads its current usable text. A configured title takes precedence for collection presentation, followed by a declared name, then the collection presentation default. No synthetic name or description is added to the canonical structure.

`SBJStructuralType.optionalPresence(of:)` distinguishes non-optionals, unset optionals and set optionals, even when the wrapped value is empty or itself an unset optional. The existing optional collection operation implementation continues to enforce cardinality zero or one. Inactive union cases and invalid addresses are resolution outcomes, not optional states.

## Traversal options and stored-state equivalence

`SBJTraversalOptions` selects discoverable properties by storage (`stored`,
`computed`), mutability (`readOnly`, `readWrite`) and declared visibility
(`publicAccess`, `packageAccess`, `internalAccess`). Select at least one option
in each dimension. Within a dimension selections are inclusive; dimensions
combine restrictively. Start from `.all` and remove unwanted flags, or use
`.editor` for writable user-facing properties. `.definition` additionally
includes presentation-excluded declarations for definition reports.

`SBJTraversalOptions.editorPresentation` is an independent, caller-selected
filter for `@SBJFieldPresentation(excludeFrom: .editor)`; the `.editor` preset
includes it. Neither `.all` nor `.definition` includes that filter. Editor-only
exclusion does not change metadata, value access, validation, overlay operands,
identity or equality. The legacy `exclude: true` flag retains its existing
shared presentation meaning. A filtered traversal is a consumer view of the
canonical graph, not an alternative definition.

`SBJStructuralTraversal` applies options before accessing property values and
preserves original declaration ordinals, including when recursing through
collections and associated enum payloads. No option exposes private or
fileprivate declarations. Explicit developer-provided names and presentations
remain separate from property traversal.

`SBJTraversalOrder` is an independent policy, not another property-inclusion flag. The shared traversal owner, bounded work scheduling and occurrence/identity boundaries are defined in [Architecture](Architecture.md#traversal-ownership).

When enabled (see [independent structural capabilities](StructuralModelGuide.md#independent-structural-capabilities)), structural equivalence is synthesized from stored instance declarations, both
`let` and `var`, including private/fileprivate state. Static and computed
properties are not compared. `@SBJExcludeFromStructuralEquivalence` omits a
stored property from its containing instance's synthesized comparison only;
it does not change discovery, validation, resource traversal, content checking
or reconstruction. `@SBJExclude` still affects discovery, not comparison.
The existing conservative behavior for uninspectable lazy, conditional and
destructured declarations remains when they have not been explicitly excluded
from comparison. A custom comparison witness may define those cases.

## Structural methods

Methods with explicit nomenclature are discovered separately from property values. Their typed signatures and nomenclature support parameterized calculations and domain operations without changing the property schema. See [Structural methods](StructuralMethods.md) for participation, invocation, nested receiver resolution and side-effect boundaries.

## Keep discovery, representation and policy independent

A read-only computed defense modifier can be useful to inspect even when no client may assign it. An excluded or private property can still affect stored-state comparison. An atomic value can have components omitted from a compact presentation but available for explicit structural inspection and navigation, subject to the normal discovery rules. Optional presence, meaningful content, structural equality, identity, and validity answer different questions. Do not make a traversal option silently change these other contracts. For instance, removing an empty inventory must not imply that the character has no meaningful content, and a private revision field must not become publicly discoverable to support change detection.

### Referenced content

`SBJReferencedContentID` is a stable, string-backed, Codable identifier for separately stored resources (for example a character portrait), not a file URL or document identity. `SBJReferencedContentTraversal.occurrences(in:path:)` discovers identifiers and contextual paths using generated structure and standard containers, including dictionary keys/values and active associated enum payloads. Arbitrary non-structured objects are leaves. It does not load files or grant permissions. Persistence and diagnostics can use the same resource references instead of reconstructing attachment knowledge from every concrete model. See `Sources/SBJStructure/SBJStructure/Public/Resources/SBJReferencedContent.swift` for the contract.
