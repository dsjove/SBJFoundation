# Public interfaces

`SBJUIVocabulary` is the shared **SwiftUI presentation vocabulary** for SBJFoundation applications and UI libraries. It offers small, reusable controls, input conventions, presentation states, and platform adapters. It does **not** own domain meaning, document persistence, reporting, help workflows, or application navigation.

## Using the package

```swift
import SwiftUI
import SBJUIVocabulary

struct ReferenceLink: View {
    let documentationURL: URL

    var body: some View {
        SBJURLButton(url: documentationURL, title: "Documentation", style: .titleAndIcon)
    }
}
```

Use `SBJAddButton`, `SBJDeleteButton`, `SBJRemoveButton`, `SBJDismissButton`, and `SBJSymbolButton` for common actions. **Delete** represents a destructive action (and can request confirmation); **Remove** represents removing an association or item without assuming deletion of its underlying resource. These actions are intentionally distinct.

`SBJSelectionMenu` and `SBJSelectionView` display selectable choices. `NumberTextField`, `SearchField`, `UnitValueControl`, and the reusable field modifiers cover common editing scenarios. Numeric/text sizing values are **layout preferences**, not guarantees of text fitting on every device or locale.

For shared visual meaning, use `SBJUIAppearance` and its appearance modifiers rather than repeating arbitrary colors and dimensions across clients. Share presentation, export, preview, and messaging controls live under `Sharing`, with `presentationChromeSuppression` used by the share host.

## Ownership boundaries

- **SBJLocalization** defines nomenclature, symbols, accessibility meaning, and other domain contracts.
- **SBJStructure** defines structural metadata and reusable Codable models such as `CodableColor`, `CodableFont`, and units. UI Vocabulary provides their SwiftUI adapters; it does not own their representations.
- **SBJFileResources** provides resource references and file-related operations.
- **SBJUIVocabulary** composes these into broadly reusable controls and UI state/presentation helpers.
- **SBJHelp** and application editors own their own feature workflows. Vocabulary additionally owns native share/export presentation through its dedicated `Sharing` area; it does not own document persistence.

The `Attachments` directory supplies a reusable attachment editor and a public Quick Look surface. The `Sharing/Documents` preview reuses that Quick Look bridge rather than duplicating native adapters. Sharing and preview controls are UI presentation surfaces, not document persistence or CloudKit management.

## Source organization

| Directory | Responsibility |
|---|---|
| `Appearance` | Shared semantic visual states, focus and selection modifiers |
| `Buttons` | General action controls |
| `Fields` | Text/numeric/unit inputs and field sizing |
| `Menus` | Choice and selection presentation |
| `Color`, `Font` | SwiftUI presentation of foundational value models |
| `ViewModifiers` | General-purpose view composition |
| `Attachments` | Existing attachment presentation and editing feature |
| `Sharing/Activities` | Native share activity types and payloads |
| `Sharing/Presentation` | Share sheets, buttons, hosts, presenter and chrome lifecycle |
| `Sharing/Documents` | Document picker, export, and preview presentation |
| `Sharing/Messaging` | Native message composition |
| `Resources` | Bundled UI/help resources |

## Availability, testing, and limitations

The manifest supports iOS 17, macOS 14, Mac Catalyst 17, watchOS 10, visionOS 1, and tvOS 17. Individual views are conditionally compiled and may not exist on every platform. Native color, font, and attachment preview behavior differs by OS. Check availability before consuming a platform-specific control.

Tests emphasize deterministic policies (menu selection, sizing) and value conversions. UI rendering, accessibility layout, Quick Look, and focus behavior also require visual or integration testing in a consuming application; compile-only view instantiation is not considered behavioral coverage.

## Sharing and document presentation

Import `SBJUIVocabulary` for `SBJShareButton`, `SBJSharePresentationHost`, `SBJSharePayload`, `ShareSheet`, `DocumentExportView`, `DocumentDestinationPicker`, `DocumentPreviewSheet`, and `MessageComposeView` (where supported).

```swift
import SwiftUI
import SBJUIVocabulary

struct ExportScreen: View {
    let exportURL: URL
    var body: some View {
        DocumentExportView(urls: [exportURL], asCopy: true)
    }
}
```

Prefer `SBJSharePresentationHost` with `SBJShareButton` for coordinated sharing. `DocumentPreviewSheet` provides a Quick Look document preview with Open and Share actions, using the same native Quick Look bridge as `AttachmentPreviewSheet`. Client applications must prepare accessible files and manage their permissions. On macOS, native panels and services are used; on iOS and Catalyst, UIKit presentation is used. These controls are conditional by platform, and are not generally offered on watchOS or tvOS.

`PresentationChromeSuppressionAction` and `EnvironmentValues.presentationChromeSuppression` are also supplied by `SBJUIVocabulary`, so hosts can temporarily suppress their chrome during a share sheet. The default action is a no-op.


## Related documentation

## Generic binding and parsed input state

`SBJAnyBinding` erases a SwiftUI binding while recording its concrete `valueType`. Recover it with `binding(as:)` only after confirming the exact type. `Binding.sbjBinding(as:)` likewise requires identical runtime types; it is not a conversion or coercion API. A mismatch violates a precondition. These APIs are main-actor isolated and excluded on tvOS and watchOS.

`SBJParsedTextDraft` keeps uncommitted text and validity separate from a typed model. `edit(_:parse:)` returns a parsed value or nil, while retaining the typed text in the draft. The caller commits only successful parses. `reset(to:)` restores formatted text and clears invalid state.

```swift
import SBJUIVocabulary

var draft = SBJParsedTextDraft()
let parsed = draft.edit("42", parse: { Int($0) })
// Commit parsed only if non-nil.
```

## Multiline text fields

`PlaceholderMultilineTextField<Placeholder>` supports inline and expanded editing of a shared text binding. Its `numberOfLines` initializers specify the established minimum-height layout. The `visibleLines` initializers opt into a fixed inline editor height based on native body-font metrics. The draft can still contain more lines than the viewport displays. Both variants keep the built-in edit-in-sheet affordance. The type is not available on watchOS or tvOS.

```swift
PlaceholderMultilineTextField(
    { Text("Notes") },
    text: $notes,
    visibleLines: 2,
    isTextEditable: canEdit,
    canExpand: canOpenEditor,
    onSubmit: nil,
    onSheetDismiss: { finishEditing() }
) {
    Button("Insert template") { notes += template }
}
```

`onSubmit` is optional: supplying it enables inline Return submission with Option–Return inserting a newline at the current selection; omitting it keeps normal multiline editing. The sheet always uses normal multiline editing and shares the original text binding. Its Done action only closes the editor. `isTextEditable` and `canExpand` are independent; leading sheet toolbar content owns its own enabled state and actions. `focusRequest` can be changed to request focus in the current presentation. The sheet accessory builder supplies a leading toolbar group; there is no dependency on any particular accessory service or client workflow. Omitting the accessory builder supplies no additional toolbar items. A one-line compact editor hides the scroll indicator without restricting draft content. Compact editing uses the native text control so visible-line sizing and keyboard handling share the same text metrics.

## Precision input and transport controls

`SBJPrecisionSlider` is a reusable bound numeric transport control with a graduated rail and pointed playhead; a zero-distance drag allows direct position selection. On tvOS it substitutes bounded step buttons and a visible value. It is useful for media transport or another precision-position feature without requiring the caller to rebuild platform interaction. Its range is an explicit UI input, not automatically a model constraint. Host code still owns domain validation and accessibility testing of the complete interaction.
