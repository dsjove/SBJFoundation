# Public interfaces

`SBJStructuredEditor` provides reusable SwiftUI editors for models that conform to `SBJMutableStructure`. It consumes structural metadata from `SBJStructure`; it does not define domain meaning or generate model metadata itself.

## Getting started

```swift
import SwiftUI
import SBJStructure
import SBJStructuredEditor

struct ModelEditor<Model: SBJMutableStructure>: View {
    @Binding var model: Model
    let presentation: SBJEditorPresentationModel

    var body: some View {
        SBJEditorScrollView(presentationModel: presentation) {
            SBJEditorView(value: $model, presentationModel: presentation, isolation: .valueSemantic)
        }
    }
}
```

Create a `SBJEditorPresentationModel` for the editing session and retain it while the view is presented. `SBJEditorView` exposes editor rows without prescribing the host scroll container. `SBJEditorScrollView` adds issue navigation and scrolling; `SBJEditorSearchView` can be hosted separately to provide search and filters.

Supply `isolation: .valueSemantic` for audited value-semantic models or an `SBJStructuralIsolation` that detaches all mutable reference state. Snapshot failure blocks editing; the baseline is captured once per document identity. Change markers compare actual visible values, including computed consequences.

When the same SwiftUI view identity can edit different documents, supply a stable `documentID` to `SBJEditorView` so the changed-only comparison baseline resets when switching documents, not on every edit.

## Editing live models

For a live reference graph, use the convenience composition with a host-owned revision:

```swift
SBJEditorCore(
	liveValue: configuration,
	revision: { currentDocumentRevision() }
)
```

The equivalent `SBJEditorView(liveValue:presentationModel:revision:...)` lets a host place the search and scroll views independently. Both editor compositions discover read-only graph links by default and use the same row projection. Binding-based initializers also accept `transactionMode: .prospectiveAutomatic(revision: ...)`. Direct assignment remains the default.

The revision closure returns a current `SBJStructuralDocumentRevision?` on the main actor; return nil when the graph is unavailable. The host must advance the revision for changes affecting address/owner continuity or authorization. A command applies to its actual live owner, after prospective checks, without a separate host-review step. A failure leaves the model unassigned. Setter completion does not establish physical delivery or feedback.

The live editor supports standard value-semantic scalar operands (Boolean, text, integer and floating point, Decimal, Date, URL, UUID, Data, and their optionals). Other operands have no prospective assignment unless an eligible descendant can be addressed. Live graph topology is not edited. Both modes use standard value controls and the shared field binding; prospective writes are checked at the normal binding write events. A rejection is shown inline without assignment. Both display overlay feedback independently from the writable control. For separately hosted live search controls, set `showsChangedFilter: false` and `includesInvariantValidation: false`; the live session has neither a detached comparison baseline nor full candidate validation.

## Ownership and dependencies

- `SBJLocalization`: semantic labels, accessibility metadata, and domain-level invariants.
- `SBJStructure`: structural metadata, validation, model construction, traversal, and collection mutation.
- `SBJUIVocabulary`: reusable buttons, fields, and presentation controls.
- `SBJLayout`: layout support.
- `SBJHelp` and `SBJFileResources`: optional bundled help and file resources.
- `SBJStructuredReport`: report catalog and PDF presentation used by the editor's structure-report affordance.

This package owns UI bindings, control selection, disclosure, validation presentation, editable projections, and editor-only navigation. It does not depend on `SBJStructuredAI`, and it does not own AI-to-visual field identity.

## Controls and editing behavior

The editor provides controls for text, numbers, dates, URLs, colors, booleans, enums, optional values, unit values, and collections. `SBJEditorRegistry` lets a client override controls and value creation. Registry-specific creators take precedence over default structural construction.

Array actions resolve the **current** collection position when invoked, rather than trusting an old row index. Sets and dictionary entries apply uniqueness checks; some collection insertions are unavailable when valid choices are exhausted. Invalid numeric or URL drafts remain in the editing control until a valid value can be committed; they do not overwrite the bound model with invalid data.

The editor projects `sbjProperties` on the `SBJStructured` type according to `SBJTraversalOptions`, whether stored or computed. The editor discovers `.all` by default; `.editor` limits discovery to writable declarations. Actual row inclusion is common to both modes, independent of discovery options: editing operations and navigation to reachable operations only. Read-only values remain available in the definition report. Codable is not required. Report documents the complete published definition, including presentation-excluded fields. Both consumers use the same canonical metadata.

### Standalone fields

A custom screen can embed `SBJEditField(root:keyPath:originalRoot:registry:)` without hosting a full editor. It uses the same metadata-driven field configuration as the automatic editor. The label/binding initializer is also available for manually configured controls; that initializer does not infer annotations from a bare binding. See [Editor annotations](EditorAnnotations.md) for an example and the limits of custom overrides.

## Search, issues, and navigation

Text search and changed/empty filters are presentation controls over structural search semantics. `SBJEditorPresentationModel` coordinates expansion and issue navigation. An issue navigation target uses human-readable path components; it is **not** a stable serialized collection-aware field identity.

## Help and structure report

The `SBJStructuredEditorNomenclature` and `SBJStructuredEditorSymbology` sets provide shared client-visible metadata. `SBJHelpConfiguration.structuredEditorHelp` registers editor and structure-report nomenclature and symbols. `SBJStructuredReport` supplies the report viewer without moving report functionality into this package.

On platforms supporting interactive editor views, the view-level `help()` methods present editor-owned help. To embed those resources in application help, register `SBJBundledContentReference.structuredEditorCoreHelp` and `.structuredEditorSearchHelp` under your own literal tokens in the help configuration’s `embeddedAssets`. See [embedded help](../../SBJHelp/Documentation/HelpSystem.md#framework-bundled-and-embedded-help).

## Platform behavior and tests

Interactive editor views are unavailable on watchOS and tvOS. Shared model/validation behavior belongs to lower-level packages and is tested there. Editor tests focus on projection, binding, collection mutation, navigation state, and creation rules—not the compiler, exact wording, or SwiftUI rendering snapshots. Interactive focus and scrolling should also be checked in a host application on supported platforms.


### Dictionary insertion

Dictionary insertion requires a developer-provided `@SBJDictionary(keyGenerator:)`. The editor first constructs the new value, then calls the generator with the current dictionary and that value. A nil result, collision or invalid key rejects the insertion. Without a generator, no add action is displayed. Existing keys are not separately editable.

## Related documentation

- [Accessibility](Accessibility.md)
- [EditorAnnotations](EditorAnnotations.md)
- [EditorGuide](EditorGuide.md)
- [TextInputPresentation](TextInputPresentation.md)

## Additional guides

- [Editor construction](EditorConstruction.md)
- [TraversalAndRendering](TraversalAndRendering.md)
