# StructuredEditor: Public API, construction, and binding

## Package responsibilities

`SBJStructuredEditor` owns SwiftUI editing, editor presentation, user interaction, bindings, and editor-specific creation overrides. `SBJStructure` owns structural metadata, default-value construction, structural traversal, and `SBJCollectionElementCreatable` container-aware creation. The editor consumes these model capabilities without creating model-specific dependencies.

## Client-facing API

- `SBJEditorView` and `SBJEditorCore` provide editor compositions.
- `SBJEditorRegistry` configures exact-type custom editors and creators, per-property line items, and proposal transforms.
- `SBJEditorPresentationModel`, editor options, navigation, and search UI expose host-controlled behavior.

SwiftUI view types and their initializers are public where hosting clients must construct them. Helpers located outside `Editor/Public` may still need public visibility, for example the extensions on `Encodable`, `Decodable`, and `Set`; directory placement alone is not a visibility contract.

## Property visibility

The editor compositions default to `traversalOptions: .all` for structural discovery. Immutable links may provide access to an editable reference owner. Both transaction modes show actual editing operations and navigation headings to them, not read-only leaves. Pass `.editor` to restrict discovery to writable declarations when that is desired. Discovery options do not alter structural validation or Report definitions.

## Construction precedence

- `SBJEditorRegistry.create(T.self)` first checks an exact-type registered creator, then delegates to `SBJDefaultValue.value(for:)`.
- `createArrayElement(T.self, existing:)` first delegates to `SBJCollectionElementCreatable` when adopted. A returned `nil` is an intentional refusal (such as exhausted available keys), **not** permission to fall back to arbitrary construction.
- For other element types, the registry uses ordinary `create(T.self)`.
- Registration is exact-type based. It does not apply recursively to optionals or to unrelated concrete generic specializations.

`registerValueTransform` prepares a proposed value for one exact writable key path. It can normalize a value or stage an external resource and return the resulting value; it may throw to reject preparation. The transform must not mutate the model. The chosen transaction strategy receives the transformed proposal and remains solely responsible for assignment. Custom editors and line items receive the same assignment-aware binding; when a property overlay is present, its writable operand is the target of customization.

## Ownership and comparison

The editor retains a Swift value snapshot for comparison, with no Codable requirement. Mutable shared reference state requires an application-owned independent snapshot. Generic binding erasure and parsed text drafts belong to SBJUIVocabulary; collision-safe set replacement and numeric parsing belong to SBJLocalization. Structural default construction and collection-aware creation belong to SBJStructure.

Pass `traversalOptions:` independently of `SBJEditorOptions` on `SBJEditorView`, `SBJEditorSearchView` and the default editor compositions. `.editor` restricts discovery to writable declarations; `.all` discovers immutable links as well. Neither option changes the common editing-operation inclusion rule. Model invariants remain independent of traversal.

## Disclosure preferences are presentation state

`SBJEditorExpansionOptions` accepts an optional `SBJEditorExpansionStore` and namespace. Its default `SBJEditorPreferencesExpansionStore` persists explicit expansion choices through `UserDefaults`, using length-delimited identifier components. A host can supply its own store, choose a distinct namespace for different documents or use `.sessionOnly` to avoid persistence. This is an independent UI preference, not a structural value, stable semantic address or persisted domain mutation. Avoid persisting automatic search-driven disclosure as if it were a user's explicit preference.
