# Architecture

Presentation depends on `SBJAssistantPresenting`, not Foundation Models. Core defines assistant lifecycle, availability states, document snapshots, conversations, change summaries and semantic resolution. `AppleFoundationModel` integrates the native session and tools; the public factory hides the concrete coordinator. The coordinator constructs a declared YAML hierarchy, measures context, and installs a session. The current prototype registers no tools; model-facing information is limited to the hierarchy and instructions. Tool adapters and review transactions exist in source but are not enabled. Host owns domain instructions, document revision and persistence. No dependency on the visual editor is required.

## Package dependencies

[SBJLocalization](../../SBJLocalization/README.md), [SBJStructure](../../SBJStructure/README.md)

See [Public interfaces](PublicInterfaces.md) for usage and [API reference](APIReference.md) for source declarations.
