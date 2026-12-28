# Traversal and rendering

`SBJStructuredEditor` projects structured values into editor rows and renders those rows using typed controls. Structural metadata and collection ordering are supplied by `SBJStructure`; the editor owns bindings, row identities, editing controls, disclosure and rendering.

## Traversal contexts

`SBJEditTraversalContext` carries the visual depth, stable logical item identifier, current index path, navigation path and branch state. Collection traversal uses `collectionChild(identifier:location:title:)` to create descendant contexts. The collection item identifier and current location are distinct: moving an identified element can change its index path without changing the row's logical identity.

A descendant inherits search criteria; transient row status, placement and disclosure state reset through `branch.child`.

## Traversal and projection

`SBJEditorValueTraversal` adapts structures, associated-value enums, optionals and collections to immediate bound editor nodes. `SBJStructure` owns structural traversal and ordering; the editor owns row projection. Typed and custom editors select the value control; they do not delete structural components. Closed rows can inspect descriptors through `SBJStructuralTraversal.traverse` to establish whether an editing operation is reachable, stopping at the first eligible operation. Closed rows never construct descendant views. Active reference paths terminate cycles without globally suppressing shared owners.

Collection ordering, titles and identity policies come from `SBJCollectionTraversal` in `SBJStructure`. A read-only projection describes the value tree; a bound projection retains live bindings. Array bindings resolve stable identifiers against current contents, with positional identity when configured identifiers are duplicated or unavailable. Set entry editing uses draft-and-commit semantics to preserve uniqueness checks.

`SBJEditorTraversalNode` separates declared value/child capabilities, actual editing operations, inclusion criteria, deferred child production and rendering. The same inclusion rule applies to both transaction modes: a row is shown when it exposes an editing operation or leads to one. Immutable links needed for navigation are headings; read-only leaves are not value rows. An empty collection with an available insertion operation or a nil optional that can be set still has a control. A disclosure and its closing divider require actual reachable/visible descendants. Search matches each exposed occurrence, not the hidden read-only values of its descendants. Definition reports can still inspect all structural metadata. The editor explicitly selects Structure’s `.editorPresentation` traversal option, independent of its read/write and storage selections. `@SBJFieldPresentation(excludeFrom: .editor)` is applied to individual occurrences; no inference from an overlay’s operand key paths is needed.

## Rendering

`SBJValueEditor` dispatches values to type-specific controls, collection editors, optional editors or supported custom editors. Controls manage SwiftUI presentation; model validation, type information and structural collection policies remain in `SBJStructure`.

## Verification

The traversal-context tests check logical identity independently of current location and confirm that child contexts inherit search criteria without inheriting transient row state. Tests for collection behavior, structural projections and filter handling live under `Tests/SBJStructuredEditorTests`.

Unnamed leaf collection members have no visible field label. Traversal identifiers, locations and navigation titles are independent of field labels. Named members retain labels; unnamed compound members retain disclosure headers for navigation. Empty field labels do not allocate a separate label row in the text or adaptive labeled editors.

Collection leaf labels use the configured element title or the actual declared name; array and set leaves without either may be visually unlabeled. Their canonical traversal titles remain available for navigation and search. The visual label is a consumer presentation decision, not missing structural information. Dictionary values fall back to the key description unless key presentation is excluded. Dictionary keys remain subject to creation constraints but are not projected as separate editable rows. Compound members retain disclosure headers.

## Contextual atomicity and summaries

The editor uses SBJStructure's effective atomicity query. Field overrides are carried in the row context, including through optional unwrapping; child contexts reset the override. Collection element hints apply to member rows. Atomic detail editors and read-only atomic rows use the shared structural summary. Custom editor registration remains a rendering capability, not a structural declaration.


### Property overlays

A property overlay occupies one logical value row at its declaring occurrence when an assignment is available, including when feedback is unavailable. The outer name and identity remain the structural property's; the normal `SBJEditField` selects a writable control from the write operand's type, constraints and presentation hints. The feedback is a separate live observation of the read operand, never replaced optimistically by the command value. When the read operand is unavailable, no feedback caption is shown. Both modes submit text proposals at Return or focus loss using the same draft lifecycle, and assignment failures join the existing field-invalid status and diagnostic presentation. No separate overlay Edit/Apply interaction exists.

Underlying discoverable components remain reachable when they have editing operations, unless explicitly excluded from editor presentation. Editor-only exclusions do not disable the overlay’s access to its original operands, and do not affect Report or semantic navigation. A reference-owned operation can be available through an immutable graph link, while replacing the link itself remains forbidden. Binding admission uses Structure's `SBJPropertyAssignment.canAssign(ownerWritable:)` for both transaction modes, followed by the mode-specific execution and validation requirements. No additional visibility annotation is required. An atomicity override does not disable the property overlay. Custom editors and value transformations target the actual writable operand, not the wrapper's storage type. A read-only overlay can remain a heading if it leads to editable descendants.
