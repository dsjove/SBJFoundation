# Traversal and rendering

`SBJStructuredEditor` projects structured values into editor rows and renders those rows using typed controls. Structural metadata and collection ordering are supplied by `SBJStructure`; the editor owns bindings, row identities, editing controls, disclosure and rendering.

## Traversal contexts

`SBJEditTraversalContext` carries the visual depth, stable logical item identifier, current index path, navigation path and branch state. Collection traversal uses `collectionChild(identifier:location:title:)` to create descendant contexts. The collection item identifier and current location are distinct: moving an identified element can change its index path without changing the row's logical identity.

A descendant inherits search criteria; transient row status, placement and disclosure state reset through `branch.child`.

## Traversal and projection

`SBJEditorValueTraversal` performs editor traversal for structures, associated-value enums, optionals and collections. Typed and custom editors select the value control; they do not delete the structural components. Structure supplies independent value and child capabilities. A value row can offer a deferred component disclosure, with the normal expansion, filter and navigation state. Closed rows do not build descendants. Component inspection through an immutable binding is read-only unless the existing prospective mode authorizes a reference-property assignment.

Collection ordering, titles and identity policies come from `SBJCollectionTraversal` in `SBJStructure`. A read-only projection describes the value tree; a bound projection retains live bindings. Array bindings resolve stable identifiers against current contents, with positional identity when configured identifiers are duplicated or unavailable. Set entry editing uses draft-and-commit semantics to preserve uniqueness checks.

`SBJEditorTraversalNode` separates node metadata, inclusion criteria, deferred child production and optional row rendering. Structural field and object projections build the editor's flat row snapshot from these nodes.

## Rendering

`SBJValueEditor` dispatches values to type-specific controls, collection editors, optional editors or supported custom editors. Controls manage SwiftUI presentation; model validation, type information and structural collection policies remain in `SBJStructure`.

## Verification

The traversal-context tests check logical identity independently of current location and confirm that child contexts inherit search criteria without inheriting transient row state. Tests for collection behavior, structural projections and filter handling live under `Tests/SBJStructuredEditorTests`.

Unnamed leaf collection members have no visible field label. Traversal identifiers, locations and navigation titles are independent of field labels. Named members retain labels; unnamed compound members retain disclosure headers for navigation. Empty field labels do not allocate a separate label row in the text or adaptive labeled editors.

Collection leaf labels use the configured element name; array and set leaves without one are unlabeled. Dictionary values fall back to the key description unless key presentation is excluded. Dictionary keys remain subject to creation constraints but are not projected as separate editable rows. Compound members retain disclosure headers.

## Contextual atomicity and summaries

The editor uses SBJStructure's effective atomicity query. Field overrides are carried in the row context, including through optional unwrapping; child contexts reset the override. Collection element hints apply to member rows. Atomic detail editors and read-only atomic rows use the shared structural summary. Custom editor registration remains a rendering capability, not a structural declaration.


### Property overlays

A property overlay occupies one row at its declaring occurrence, including when feedback is unavailable. The outer name and identity remain the structural property's; the displayed value is the overlay's read operand. The command editor uses the underlying writable operand's type, constraints and presentation hints. It holds a local draft and submits its parsed value only on Apply. The observed value is never replaced optimistically by the command value. Read-only overlays have no command control. An atomicity override does not disable the overlay. The value row retains the normal component disclosure for its canonical discoverable children, including when the overlay owner cannot be replaced.

In prospective mode, an immutable outer property can still expose a command when its referenced overlay owner has opted into prospective checks. The outer property itself is never replaced. An unavailable read does not mean that the write operand is optional or that an otherwise eligible write must be hidden. In direct editing, the overlay follows the existing writable binding policy. Registered exact-type custom editors retain their direct-mode presentation precedence.
