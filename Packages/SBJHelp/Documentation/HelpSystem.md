# Help System

SBJHelp owns the reusable Help presentation and rendering system. Applications provide their own help resources and application-specific token values; Feature packages integrate their own help pages.


## Source organization

`SBJBundledContentReference` lives with the Foundation/resource support and is the generic reference/loading boundary for asset-catalog data sets and ordinary bundle resources.

`SBJBundledContentReference` itself lives in SBJFileResources; `Packages/SBJHelp/Sources/SBJHelp/` contains:

- `SBJHelpTemplateRenderer` — standard and caller token expansion.
- `SBJHelpContentPresenter` / `SBJAnyHelpContentPresenter` — format-specific presentation boundary.
- `SBJHTMLHelpPresenter` — WebKit presentation for existing HTML help.
- `SBJMarkdownHelpPresenter` — native SwiftUI presentation for Markdown help.
- `SBJHelpSheet` — shared navigation chrome, About entry point, and presenter dispatch.
- `SBJHelpTrigger` — sheet and first-use presentation behavior.
- `SBJHelpLink` — standard entry control for new application code.
- `SBJHelpConfiguration` — application metadata, About/style resources, and shared substitutions.

## Content types

Help formats are identified by `UniformTypeIdentifiers.UTType`; SBJHelp does not define a
parallel `SBJHelpFormat` enumeration or identifier namespace.

`SBJBundledContentReference` is the generic reference for both asset-catalog data sets and ordinary bundle
resources. It carries a `displayName` because resources outside the help system also need a
human-readable presentation name. For bundle resources, `resourceName` is optional: when omitted,
it is derived from `displayName` with `String.sanitizedFilename(removeSpaces: true)`. This keeps the
visible name and default filename convention in one place while still allowing an explicit resource
name when they intentionally differ.

```swift
let html = SBJBundledContentReference(
    displayName: "Recipe Details",
    subdirectory: "help"
)

let catalogData = SBJBundledContentReference(
    displayName: "Recipe Details",
    dataAsset: "help/RecipeDetails",
    contentType: .html
)
```

For asset-catalog data sets, the content type normally comes from `NSDataAsset.typeIdentifier`; an
explicit type overrides it. For bundle resources, the type is inferred from the filename extension
unless explicitly overridden.

HTML help uses the standard `SBJBundledContentReference.help(...)` factory, which supplies the `html` extension,
the lowercase `help` source subdirectory, and `.main` bundle. Application call sites normally need
only the display name; the sanitized display name becomes the resource filename automatically.

## Framework-bundled and embedded help

Register literal tokens in `SBJHelpConfiguration.embeddedAssets` to compose bundled help from independently owned resources. Only references in the current source are expanded; nested resources use the same configuration and repeated resource identities terminate recursion. Per-presentation substitutions override embedded tokens.


## Presenter dispatch and extension

The built-in presenter registry supports HTML and Markdown. Presenter selection uses the asset's
resolved `UTType`; a presenter may also be supplied explicitly.

A future format does not require a change to `SBJBundledContentReference` or `SBJHelpSheet`. Define or obtain an
appropriate `UTType`, conform a presenter to `SBJHelpContentPresenter`, and pass its type-erased
form where help is presented.

```swift
struct PlainTextHelpPresenter: SBJHelpContentPresenter {
    let contentType: UTType = .plainText

    @MainActor
    func makeView(source: String) -> AnyView {
        AnyView(ScrollView { Text(source).padding() })
    }
}
```

This boundary is intentionally representation-focused: shared navigation, About, automatic
first-use behavior, and token expansion do not belong to individual presenters.

## HTML help and template tokens

HTML remains a first-class format because existing applications have substantial authored content.
`SBJHTMLHelpPresenter` uses `WKWebView`; there is no requirement to rewrite existing help.

`SBJHelpTemplateRenderer` preserves the established substitutions:

- `TITLE`
- `DISPLAY_NAME`
- `VERSION`
- `COMPANY_NAME`
- `EMAIL`
- `ICON`
- `STYLE_SHEET`
- `SF_<symbol>\\` for SF Symbol images
- `AS_<asset>\\` for application asset images

Configuration substitutions are applied after standard substitutions, and per-presentation caller
substitutions are applied last. Later values therefore override earlier values.

SF Symbol and application-asset token rasterization remains HTML-renderer work because those
values become embedded image data inside the HTML document. UI controls surrounding the document
do not hard-code symbol strings; they use `SBJSymbology`.

## Markdown help

Markdown data assets use `SBJMarkdownHelpPresenter`. Template substitutions occur before Markdown
parsing, so standard and caller tokens work for Markdown as well as HTML. The presenter converts
the expanded source to `AttributedString` and displays it in a native SwiftUI scroll view.

HTML and Markdown use the same bundled resource convention.

## Help entry control and Mac Catalyst

`SBJHelpLink` is the semantic help entry point for new code. It always routes into the same
SBJHelp trigger, sheet, and presenter pipeline.

Where `SwiftUI.HelpLink` is available, `SBJHelpLink` uses it. The SwiftUI API is explicitly
unavailable in the iOS SDK, and Mac Catalyst compiles against that SDK surface. On iOS and Catalyst,
`SBJHelpLink` therefore uses an `SBJSymbolButton` with `SBJHelpSymbology.help` as the
platform fallback. This is a presentation fallback only; help behavior and content are identical.

The platform conditional must remain compile-time. Referencing `SwiftUI.HelpLink` in an iOS or
Catalyst code path is a compile error even if guarded only by a runtime availability check.

`SBJHelpToolbarButton` is the toolbar-placement variant. It intentionally renders a plain SwiftUI
`Button`/`Label` rather than `HelpLink` or `SBJSymbolButton`, so SwiftUI can collapse and relocate the
item as ordinary system toolbar content (including horizontal-to-vertical toolbar transitions). It
uses the same `SBJHelpTrigger` and `SBJHelpSheet` pipeline; only the visible control differs.

## Shared UI vocabulary

Help-owned UI symbols are semantic entries in `SBJSymbology`, including Help, About,
Dismiss, unavailable/unsupported help, page down, and scroll-to-top. Help views consume those
references through `Image`, `Label`, or `SBJSymbolButton` rather than embedding raw SF Symbol names.

The HTML `SF_...\\` token mechanism is intentionally different: those symbol names are authored
content embedded in existing HTML and are resolved by the HTML template renderer.

## About

About is a help resource, not a separate application workflow. `SBJHelpConfiguration.aboutAsset`
defaults to the `help/About.html` bundle resource and uses the same lookup, token expansion, presenter, and
sheet implementation as ordinary help. When present, About appears in the help sheet toolbar.

This convention deliberately gives every application a consistent location for About/version/
support information without requiring each app to allocate another navigation destination.

## Automatic first-use presentation

`SBJHelpTrigger` supports the `auto` behavior. Presentation history is keyed by the help
asset's stable `fullName` and stored in `UserDefaults`. About can independently use the same
mechanism through `SBJHelpConfiguration.autoPresentAbout`.

## Testing contract

`Tests/SBJHelpTests/Content/SBJHelpTests.swift` protects the semantic boundary rather than
snapshotting Apple UI. It verifies:

- filename-extension to `UTType` resolution;
- explicit content-type precedence over an asset catalog identifier;
- asset-catalog type-identifier resolution;
- default bundle-resource filenames derived from `displayName` with `sanitizedFilename(removeSpaces: true)`;
- Foundation bundle-resource loading and content-type inference;
- bundled structure-editor-core and structure-editor-search help availability;
- recursive embedded-help expansion and standalone fragment presentation without nesting document envelopes or duplicating the stylesheet;
- built-in HTML/Markdown presenter selection;
- construction of `SBJHelpLink(asset:)` on the current target (important for Catalyst compilation);
- use of shared semantic image references for Help UI.

Apple's own `HelpLink`, WebKit, and SwiftUI rendering behavior are not duplicated in unit tests. On native macOS the shared Help sheet supplies a minimum and preferred viewport size independent of the presenter's intrinsic size; other platforms retain adaptive sheet sizing. Verify standalone fragment and full-document presentation, scrolling, dismissal and About navigation on native macOS and Mac Catalyst, including Help opened from another sheet.

## Semantic image tokens

Prefer `NOM_<id>\` for documented controls and actions, so their symbol, title, and explanation come from the same nomenclature as the UI. Use `UI_name\` only when the image is illustrative and does not correspond to a full nomenclature entry. `SF_symbol.name\` and `AS_assetName\` remain available for help-specific imagery; avoid replacing semantic controls with raw image names.

## Resource directory layout

Source resources are organized into `Resources/help`, but runtime lookup must not rely on that directory surviving resource processing. SwiftPM `.process` recursively processes files and places otherwise-unprocessed outputs at the resource bundle top level; preserving a directory hierarchy requires `.copy`. Xcode bundle-resource processing similarly guarantees placement in the bundle resource area, not the source-tree group hierarchy. `SBJBundledContentReference` therefore tries the authored subdirectory first and the bundle root second.

## Package boundary



## Nomenclature-driven help

An item's `SBJNomenclature` supplies its title, summary, details, symbol,
accessibility label and accessibility hint. `details` is the canonical longer
explanation, including interaction instructions where appropriate. Do not
create a parallel `help` string or repeat this explanation in HTML.

The owning module declares an `SBJNomenclatureSet` of stable nonlocalized IDs.
Register it in `SBJHelpConfiguration.addNomenclatureSet(_:)`. Help HTML embeds
`NOM_<id>\` as a standalone entry. The renderer substitutes a complete
semantic HTML section with the symbol, title and description. CSS classes
`sbj-nomenclature`, `sbj-nomenclature-heading`, `sbj-nomenclature-title`,
`sbj-nomenclature-summary`, and `sbj-nomenclature-details` belong in the
shared help stylesheet, never in individual entries. Use `UI_<id>\` only for
an image reference with no corresponding nomenclature item. Context-specific
operations should use context-specific stable IDs; a generic "Remove" entry
must not describe deleting a file and removing a display section identically.

Unregistered `NOM_` tags remain visible instead of silently substituting an
incorrect description. Embed a complete entry rather than a fragment such
as `Use NOM_add\ to ...`, which would duplicate its descriptive content.

Use nomenclature-aware UI controls directly. Do not recreate its label and symbol in an intermediate `SBJLabeledSymbol`, and do not use the removed `SBJNomenclature.labeledSymbol` conversion property. See [Nomenclature integration](../../SBJLocalization/Documentation/NomenclatureIntegration.md).

## Help integration details

## HTML help

A complete control/action entry in help is authored as a standalone token:

```html
NOM_restoreAttachment\
```

The token's ID must match a registered `SBJNomenclatureSet` key (the ID above is illustrative, not a guarantee that such a key exists in every application). The HTML file must not repeat the action explanation beside the token. Higher-level workflows and conceptual documentation remain ordinary HTML prose. Use `UI_<id>\` only for decorative/reference-only imagery without an appropriate nomenclature entry.

Register the owning set in the configuration passed to the help renderer:

```swift
var configuration = SBJHelpConfiguration.standard
configuration.addNomenclatureSet(MyFeatureNomenclature.self)
```

The configuration includes common/help nomenclature by default; embedded help from other packages requires the corresponding sets to be registered. `addNomenclatureSet(_:)` merges keys, with later values taking precedence, so collisions are design defects rather than a localization mechanism. Unknown `NOM_` references remain visible to expose registration errors.

## Shared stylesheet

A help resource may be a complete HTML document or a fragment. Complete authored documents retain their envelope and load the `SBJHelp` stylesheet via `<style>STYLE_SHEET</style>`. A fragment rendered as standalone help automatically receives a document envelope with the shared stylesheet, escaped title, UTF-8 encoding and viewport metadata. Recursive embedding does not apply that envelope; embedded fragments inherit the host document's stylesheet. The canonical CSS is `SBJHelp/Sources/SBJHelp/Resources/Help.css`. The renderer creates the semantic `sbj-nomenclature` section, heading, title, summary, and details elements. Keep typography, spacing, and responsive/light-dark presentation in this shared stylesheet—not in a nomenclature string or app-specific HTML block. `styleSheetAsset` remains an optional exceptional additional CSS input; it is **not** an invitation for each app to maintain a competing design.

