# SBJStructuredAI

Natural-language interaction with annotated SBJStructure models without coupling the host UI to Apple Foundation Models. The native model receives a complete declared schema using a selectable structural encoding (compact JSON Schema by default, or YAML with or without anchors or expanded key paths) and uses typed tools for live reads, collection inspection and reviewed mutations. The package retains its legacy deployment targets; AI is available only on supported OS/device configurations.

## Example

```swift
let assistant = SBJAIAvailability.makeAssistant(
    snapshot: { currentDocument },
    domainInstructions: "The business domain is an inventory."
)
assistant?.prewarm()
```

Here `currentDocument` is the host's optional `SBJAssistantDocument` snapshot. Call from the main actor. Supply a persistence callback for editable, structurally mutable documents. The default model is on-device; existing optional Private Cloud Compute support does not require access to build the package.

Choose `SBJJSONSchemaStructuralEncoding(useReferences: false)`, `SBJExpandedKeyPathEncoding()` or `SBJYAMLStructuralEncoding()` (or `useAnchors: false`) to compare representations independently of model selection. All strategies optionally include the live document snapshot in initial instructions; the default is schema only.

The full schema and registered tools must fit the selected model's context. If they do not, the assistant reports the measured size when available without truncation.

## Validation

Build and run tests in Xcode using a supported SDK and the sibling SBJLocalization and SBJStructure packages. Deterministic semantic tests do not require a model. Native live tests are opt-in with `SBJ_RUN_LIVE_QUERY_TESTS=1` or `SBJ_RUN_LIVE_CONTINUITY_TESTS=1` on a supported device.

## Documentation

- [Public interfaces](Documentation/PublicInterfaces.md)
- [Architecture](Documentation/Architecture.md)
- [API reference](Documentation/APIReference.md)


Session instructions permit ordinary domain conversation and apply key-path output rules only to explicit key-path requests. Built-in instructions contain no illustrative schema examples. Mutation guidance is included only when the document is editable, its root supports mutation, and a persistence callback is supplied (the same policy as mutation tool registration). Public instruction inspection conveniences default to read-only guidance; pass `allowsMutation: true` to inspect editable-session instructions.

The assistant factory accepts `documentName` (for example, `"Character"`) independently of domain instructions. The default is `"document"`. Anchored schema prompts emit `document` before `anchors`; these are model-facing YAML-like prompts with forward references, not standard YAML parser input. YAML key path answers use periods; native tool arguments remain arrays of components.

The default JSON Schema strategy uses unconstrained leaves, `description` for aliases, `required` for optional fields, standard array/dictionary schemas, and `$defs`/`$ref` when reuse reduces the compact JSON byte count. Sets use dictionary-shaped discovery with `x-set: true` to preserve existing path rules. Native tool arguments and live data addressing are unchanged.
