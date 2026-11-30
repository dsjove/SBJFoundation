# Public interfaces

The assistant is a prototype. Use `SBJAIAvailability.state` and `.isVisible` to decide whether to offer the assistant. `makeAssistant(snapshot:persist:domainInstructions:rootWord:usePrivateCloudCompute:traversalOptions:diagnostic:displayError:)` is main-actor isolated and returns an optional `any SBJAssistantCoordinating & SBJAssistantPresenting`. It returns nil on unsupported platforms; disabled or preparing models still have a presentation state. The native adapter requires FoundationModels, excludes watchOS/tvOS and x86_64, and checks iOS/macOS/Mac Catalyst/visionOS 27 availability.

## Host contract

`SBJAssistantDocument(id:revision:model:allowsEditing:)` identifies the host snapshot. Supply a closure that returns the current document or nil. Domain instructions are host-provided; `rootWord` defaults to `root`. The optional persistence callback accepts the candidate root, identity, revision and completion. Do not assume persistence is called by the current hierarchy-only prototype.

`SBJAssistantCoordinating`: `activate()` and `deactivate()` delimit presentation; `synchronize()` invalidates stale document context; `prewarm()` optionally prepares an idle backend; `hasDocument` reports document availability.

`SBJAssistantPresenting`: conversation messages, availability, shortcuts, response/persistence state, pending proposal and feedback are UI inputs. `submit`, `stop`, `startNewSession`, `approve`, `reject` and `selectShortcut` are interaction actions. `exportText` is explicit and may contain sensitive document content if diagnostics are present.

`SBJAssistantView` renders the presentation protocol and accepts `SBJAssistantViewOptions` and optional host content via view-builder slots. `SBJAssistantState` distinguishes ready, unsupported, disabled, preparing and unknown. Only ready permits chat; unsupported hides the entry point.

## Current model-facing behavior

The session is supplied a YAML hierarchy of declared fields, not the instance data. Tags `!o`, `!a`, `!s`, `!d` express optional, array, set and dictionary. Anchors and aliases reuse identical compound shapes; field aliases are comments. Paths begin with the configured root word and use declared field names. Anchors are not path components. Collection positions use `@` followed by a one-based ordinal; `*` denotes an unknown member. The whole definition is measured against the native context budget rather than silently truncated.

**Tool availability:** `sessionTools` in `SBJAIAssistantCoordinator.swift` has every registration commented out. The native read-value, read-keys, read-description, leaf mutation and collection mutation adapters are implemented but not registered. The assistant cannot currently read live values or write the document. It can answer questions about the declared hierarchy.

The semantic layer and transaction machinery support exact-path resolution, typed validation, explicit approval and host persistence for tool development. These are implementation components, not currently enabled assistant capabilities. `SBJAIInstructions.swift` defines the model protocol and tool instructions.
