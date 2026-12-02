# Public interfaces

Use `SBJAIAvailability.state` and `.isVisible` to decide whether to offer the assistant. `makeAssistant(snapshot:persist:domainInstructions:model:traversalOptions:diagnostic:displayError:)` is main-actor isolated and returns an optional `any SBJAssistantCoordinating & SBJAssistantPresenting`. It returns nil on unsupported platforms; disabled or preparing models still have a presentation state. The native adapter requires FoundationModels, excludes watchOS/tvOS and x86_64, and checks iOS/macOS/Mac Catalyst/visionOS 27 availability. Legacy deployment targets are unchanged.

## Host contract

`SBJAssistantDocument(id:revision:model:allowsEditing:)` identifies the host snapshot. Supply a closure that returns the current document or nil. Domain instructions are host-provided. The optional persistence callback accepts the candidate root, identity, revision and completion. Without this callback, the assistant is read-only. On successful persistence, atomically validate the expected identity/revision and advance the revision. The default session uses Apple Intelligence on-device; `.privateCloudCompute` remains optional and requires an eligible model and access.

`SBJAssistantCoordinating`: `activate()` and `deactivate()` delimit presentation; `synchronize()` invalidates stale document context; `prewarm()` optionally prepares an idle backend; `hasDocument` reports document availability.

`SBJAssistantPresenting`: conversation messages, availability, shortcuts, response/persistence state, pending proposal and feedback are UI inputs. `submit`, `stop`, `startNewSession`, `approve`, `reject` and `selectShortcut` are interaction actions. `exportText` is explicit and may contain sensitive document content if diagnostics are present.

`SBJAssistantView` renders the presentation protocol and accepts `SBJAssistantViewOptions` and optional host content via view-builder slots. `SBJAssistantState` distinguishes ready, unsupported, disabled, preparing and unknown. Only ready permits chat; unsupported hides the entry point.

## Model-facing behavior

The session receives the complete declared, root-relative key listing. `SBJSemanticReadSnapshot.structuralDescription()` returns this listing independently of instance contents. Each row contains a comma-separated key path, optional trailing container tag and comment aliases. The model selects relevant paths by meaning; Swift validates concrete tool arguments. The artificial root word is not a path component or a factory parameter. Native paths are arrays of strings. `*` is an unspecified array/dictionary member; `@n` is a one-based array ordinal. The whole listing is measured against the native context budget rather than silently truncated.

`readValue`, `readKeys`, `readDescription` and `readCollectionState` are enabled. `mutateValue` and `mutateCollection` are enabled for editable structurally mutable documents with persistence. Changes require explicit review, typed validation and successful host persistence. The existing collection and leaf transaction machinery remains authoritative. See [Architecture](Architecture.md) for details.

On OS 27, pass `model: .system`, `.privateCloudCompute`, or `.model(instance, availability: { ... })` to the platform-independent factory overload. `instance` conforms to FoundationModels.LanguageModel; the host owns its construction. The availability closure is used for custom providers only (default: ready). Use `state(for:)` and `isVisible(for:)` for the selected provider, or the coordinator availability after creation. The legacy factory and static properties continue to select the system model. URL loading is reserved, not implemented. The selection type and factory are available on every supported deployment target; unsupported SDK/platform/architecture builds expose only `.noAI`. Backend-capable builds expose the other selections; native model injection requires OS 27. Unsupported runtimes return nil without resolving the selection. Custom providers do not use system token accounting; their context limits are enforced by their provider/session.
