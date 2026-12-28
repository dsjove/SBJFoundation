# Public integration

The assistant takes a host and an immutable configuration. Most applications should supply only domain guidance and the appropriate host, retaining the package's defaults.

```swift
let assistant = SBJAssistant(
    host: SBJAIHost(type: Character.self),
    configuration: .init(domainInstructions: "The user is interacting with a character sheet.")
)
```

A metatype host provides declaration evidence without a live instance. A live host supplies a current document snapshot and revision; the default structural editing mode additionally requires an isolated, atomic commit contract. A live reference model may explicitly select `transactionMode: .prospectiveAutomatic` for single-property precheck and setter application, without the structural commit callback. This is a mode selection, not a default change. See [Document transactions](DocumentTransactions.md) for editing.

Configuration separates model selection, tool scope, knowledge integration and resolution traversal order; resource policy is framework-owned. The public `traversalOrder: SBJTraversalOrder` parameter is forwarded to Semantics for both declaration and live resolution. The default retains ownership-first; an application can select `.siblingFirst` to explore peer nodes before their descendants. It may change which work fits a bounded search and the order of equally ranked candidates, but not match weights, exact navigation, vocabulary projection, available tools or transaction mode.

```swift
let configuration = SBJAIConfiguration(
	traversalOrder: .siblingFirst
)
```

The selected order is recorded in the configuration audit, not supplied to the model as instructions. The default is designed for Apple on-device inference with a large structured domain, selecting vocabulary on initial registration by default, not imposing it on other configurations. Concrete defaults are declared in the public initializers in Sources/SBJStructuredAI/Assistant/Configuration. Change them there for package-wide experiments; do not duplicate them in applications or documentation.

Resolution scope permits resolve and describe, including live member selection if connected. Read-only scope adds current-value retrieval. Full scope permits supported path changes if authorized. The scope is a ceiling, never a grant of host permission. The current source registers resolve, describe and read, with write in prospective mode and write plus transform in structural mode when mutation authority is connected. A connected command handler and permitted external method add invoke; where structural mutation and command authority coexist, transform replaces standalone write (one assignment is a valid transform). The compact native schema replaces the measured oversized representation, but its combined registration has not yet been measured on-device. See [Mutation direction](MutationDirection.md).

For an explicitly opted-in experiment, a host could construct the configuration with `toolScope: .readOnly`; this does not make an unavailable document readable. The application retains control of domain tone and conversational perspective.

Use the assistant directly or the [presentation](Presentation.md) manager/session. Provider implementers consult the provider protocol in source for measured capacity, registration, session creation and response contracts. Optional capabilities remain explicit rather than silently substituting another provider.


## Application ownership

Domain guidance can define perspective; for example, a character-sheet application may instruct the model that “my” refers to the active character. This belongs to application instructions, not structural matching.

Retain the assistant or presentation session at the application lifetime boundary, not on each view refresh. Synchronize after independent document changes. Acquisition and default model preparation are independent of document access; optional early registration checks the host capability envelope without traversing live content. See [Presentation](Presentation.md) for integration examples and recovery behavior.

Provider session registration carries effective settings explicitly from the assistant configuration. It does not have its own communication or response generation defaults.

Phase 6C removes `SBJAIProvider.toolEvidenceDescription`: evidence accounting is framework-owned and provider-independent. Custom providers continue to receive typed `SBJPathResponse` from the execution callback.


Knowledge integration supports `.vocabulary(options:)`, `.vocabularyPreferred(options:)` and `.discovery`. Use DataDefinition inclusion options for aliases, summary, description, structural hierarchy and enum values. The former outline, catalog and complete initial policies are removed.

For an assistant that is expected to be used soon after initialization, configure `prewarmsSession: true`. The existing preparation lifecycle then prepares the static registration and requests warming of the compatible session before submission. Other consumers retain the model-only default. No inference or tool call is issued during preparation. Actual capability, prompt budget and session identity are rechecked on submission.
