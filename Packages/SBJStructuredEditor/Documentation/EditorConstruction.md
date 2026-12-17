# StructuredEditor: Public API, construction, and binding

## Package responsibilities

`SBJStructuredEditor` owns SwiftUI editing, editor presentation, user interaction, bindings, and editor-specific creation overrides. `SBJStructure` owns structural metadata, default-value construction, structural traversal, and `SBJCollectionElementCreatable` container-aware creation. The editor consumes these model capabilities without creating model-specific dependencies.

## Client-facing API

- `SBJEditorView` and `SBJEditorCore` provide editor compositions.
- `SBJEditorRegistry` configures exact-type custom editors and creators, per-property line items, and binding overrides.
- `SBJEditorPresentationModel`, editor options, navigation, and search UI expose host-controlled behavior.

SwiftUI view types and their initializers are public where hosting clients must construct them. Helpers located outside `Editor/Public` may still need public visibility, for example the extensions on `Encodable`, `Decodable`, and `Set`; directory placement alone is not a visibility contract.

## Property visibility

`traversalOptions: .editor` is the default. Both stored and computed properties remain discoverable in Structure, but the automatic editor projects writable properties only. Pass `.all` to include read-only rows. The policy is inherited by nested objects and collection payloads, applies to text search, and does not alter structural validation or Report definitions. Host views can pass an updated options value to implement a future toggle.

## Construction precedence

- `SBJEditorRegistry.create(T.self)` first checks an exact-type registered creator, then delegates to `SBJDefaultValue.value(for:)`.
- `createArrayElement(T.self, existing:)` first delegates to `SBJCollectionElementCreatable` when adopted. A returned `nil` is an intentional refusal (such as exhausted available keys), **not** permission to fall back to arbitrary construction.
- For other element types, the registry uses ordinary `create(T.self)`.
- Registration is exact-type based. It does not apply recursively to optionals or to unrelated concrete generic specializations.

`registerBinding` is a property-specific override based on root type and writable key path. It is intended for cases where editing requires a transformation outside the model property itself. A binding override does not redefine the value's model metadata.

## Ownership and comparison

The editor retains a Swift value snapshot for comparison, with no Codable requirement. Mutable shared reference state requires an application-owned independent snapshot. Generic binding erasure and parsed text drafts belong to SBJUIVocabulary; collision-safe set replacement and numeric parsing belong to SBJLocalization. Structural default construction and collection-aware creation belong to SBJStructure.

Pass `traversalOptions:` independently of `SBJEditorOptions` on `SBJEditorView`, `SBJEditorSearchView` and the default editor compositions. `.editor` selects writable properties; `.all` includes read-only rows. Model invariants remain independent of traversal.

## Disclosure preferences are presentation state

`SBJEditorExpansionOptions` accepts an optional `SBJEditorExpansionStore` and namespace. Its default `SBJEditorPreferencesExpansionStore` persists explicit expansion choices through `UserDefaults`, using length-delimited identifier components. A host can supply its own store, choose a distinct namespace for different documents or use `.sessionOnly` to avoid persistence. This is an independent UI preference, not a structural value, stable semantic address or persisted domain mutation. Avoid persisting automatic search-driven disclosure as if it were a user's explicit preference.
