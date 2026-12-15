# Public API

The public integration surface is intentionally small. The LLM is a conversational translator between User and Information Source. The Schema Actor, structural requests and responses, projection, transaction validation and bridge are not public APIs. Model preparation, resource measurements, general conversation and structural sessions and candidate-bound review are implemented. Synchronization invalidates live references and proposals, cancels active inference, and retains completed conversation and static schema. Model preparation does not access the application document; connected runtime operations use the host reader on demand. URL resource loading throws `resourceLoadingNotSupported` when enabled, without attempting filesystem access.

## Host integration

`SBJAIHost<Root>` accepts either a metatype alone, or explicit read and optional atomic commit closures. `SBJAIHost<Void>()` configures no application Information Source. `Root` is not restricted to a single protocol so that the actor can preserve support for all SBJStructure-supported root shapes. Each `SBJStructuralDocument` carries identity, revision, content, structural isolation and editing policy. The read-only `SBJStructuralDocument(id:revision:content:)` initializer needs no isolation contract; pair it with a reader-only host and no method authorization. Host method authorization defaults to denial. A method's declared effect is not authorization. An optional `SBJAICommandHandler` separates stable destination resolution, validation, authorization and dispatch. The dispatch completion reports executed, not executed or indeterminate; it is independent of inference cancellation. No handler is called until structural execution is connected.

```swift
import SBJStructuredAI
import SBJStructure

// Inside a main-actor-isolated host that owns a structured document:
let host = SBJAIHost(read: readDocument, commit: commitDocument)
let assistant = SBJAssistant(host: host, configuration: .init(
    model: .system,
    communication: .autonomous,
    initialSchema: .automatic,
    nomenclature: .essential,
    encoding: .yaml(anchors: false),
    domainInstructions: "Application-specific semantic guidance."
))
// General conversation when no structural source is supplied.
try await assistant.prepare()
try await assistant.send("Hello.")
```

## Model and policy

`SBJLanguageModel` selects no inference, system model, private cloud, an injected native model where supported, a model resource URL, or a custom provider. Native inference is isolated from the Schema Actor. The URL is representable on all platforms. No CoreAI dependency is linked: the dependency declares OS 27 minimums incompatible with our earlier deployment targets; no fallback is permitted. The injected native case is available only where the SDK and architecture allow it.

`SBJAIConfiguration` independently selects model, guided/autonomous communication, YAML (anchors opt-in), schema disclosure, nomenclature, domain instructions and verbosity. JSON Schema and expanded paths are reserved, explicitly unsupported evidence encodings. Strategy and encoding implementation interfaces are internal. Domain instructions and verbosity are application-owned choices and apply to text-only and structurally connected sessions. See [Instruction contract](InstructionContract.md). Defaults are the system model, enabled, autonomous communication, automatic schema, essential nomenclature, YAML without anchors, empty domain guidance and concise verbosity. These choices target the on-device model provisionally, not an empirically established optimum. Initial schema breadth and nomenclature detail are public, independent policies; their implementation and resource management remain internal. No custom projection protocol is exposed.

### Initial static disclosure

`SBJAIInitialSchema` selects declaration breadth and structural detail:

| Case | Intended disclosure |
| --- | --- |
| `dataDefinition` | Static title/key vocabulary in session instructions, independently configurable. No runtime values or declaration addresses. |
| `discovery` | No initial application declarations; discover through dialog. |
| `outline(depth:)` | Coherent outline to positive declaration depth (root children = 1). |
| `catalog` | Complete accessible declaration topology with abbreviated structural metadata; detailed constraints and method arguments on demand. |
| `complete` | Complete accessible static structural metadata, subject to nomenclature policy. Report a resource limitation if it cannot fit. |
| `automatic` (default) | Select coherent static projection within provider resources, reserving capacity for dialog. Be conservative if capacity is unknown. |

For `.dataDefinition`, `SBJAIDataDefinition` selects independently which fields are included and whether relationships are preserved:

```swift
let configuration = SBJAIConfiguration(
    communication: .autonomous,
    initialSchema: .dataDefinition,
    dataDefinition: .init(aliases: true, summary: false,
                          description: false, structural: false, enumValues: false)
)
```

These are the default DataDefinition options. A primary name is always included: use the resolved declared title or the readable structural key if none exists. Default YAML is a dictionary from each distinct primary name to the union of its aliases (a bare mapping key when there are no aliases or definitions). Nonstructural projection omits synthetic collection slots. Static enum case names and case nomenclature are omitted by default; `enumValues: true` includes them. DataDefinition primarily supplies vocabulary for resolution, rather than comprehensive structural disclosure. Declared associated-value fields remain available in either mode. When summary and/or description are enabled, equal disclosed definitions consolidate; conflicting definitions are retained separately. Structural mode preserves relationships and repeated names. Description is the existing `SBJNomenclature.details`, not a new metadata field. `.automatic` considers DataDefinition first within its resource budget; an explicit `.dataDefinition` request is not silently replaced. The separate nomenclature policy still controls on-demand declaration evidence and other initial schema projections.

`SBJAINomenclatureDisclosure` selects semantic vocabulary for the disclosed declarations:

| Case | Intended disclosure |
| --- | --- |
| `onDemand` | Structural keys only; request nomenclature explicitly. |
| `essential` (default) | Declared titles and aliases. |
| `complete` | All declared nomenclature, including supplementary descriptions and terminology. |
| `automatic` | Prioritize titles and aliases, then adapt supplementary detail to model usefulness and resources. |

All strategies disclose only static compile-time information. Runtime collection member names, identities, and leaf values are always on demand. No runtime preloading configuration exists. Structural keys remain authoritative for addressing. Omitted information remains discoverable through dialog. Concrete static projections and depth validation are implemented independently of inference. YAML representation of projected static knowledge and requested runtime evidence is implemented internally, with anchors opt-in. JSON Schema and expanded paths remain reserved strategies. Automatic resource selection, model-facing request adaptation and effective disclosure auditing are implemented by the bridge. See [Structural representation](StructuralRepresentation.md).

## Conversation and presentation

`SBJAssistant` offers preparation, natural-language submission, cancellation, reset, availability, activity, candidate-bound review and event subscriptions. Independent subscribers are intended for SwiftUI, speech and application-specific presentations. No SwiftUI or speech framework dependency is needed to use the core interface. `SBJSpeechInput` and `SBJSpeechOutput` are optional substitution contracts. `SBJAssistantView` provides a text conversation with explicit presentation options. Speech services are injectable; optional native adapters are available on supported platforms. `SBJAssistant` uses Observation for messages, activity and audit changes; independent event streams remain available. The observable `SBJAssistantViewModel` owns draft and presentation actions without duplicating the conversation, and samples provider availability because providers need not be observable. A retained `SBJAssistantSession` accepts an async throwing app-owned assistant factory, shares acquisition with optional prewarming, and retains its manager on preparation failure. `SBJAssistantView(session:acquire:)` supplies the default acquisition and conversation presentation; `SBJAssistantSessionView` supports custom content with the same acquisition shell. The default view has no toolbar; public components and individual `SBJAssistantActionView` controls allow custom composition, with the `sbjAssistantLifecycle(viewModel:)` modifier managing shared availability and audio cleanup. See [Presentation](Presentation.md). Pending document review is exposed through the observable assistant and presentation manager. `SBJAIAudit` is an immutable exportable journal of observed events. Review change strings are display evidence only, never executable addresses.

## Provider integration

`SBJAIProvider` and `SBJAIProviderSession` are substitution boundaries for external inference. They expose availability, preparation, context capacity and token counting; the session receives user/context messages, tool definitions and optional structured response schema, returning text, structured data or identified tool calls. The bridge, not the provider, dispatches structural operations and interprets wire formats. JSON Schema tool arguments do not determine structural evidence encoding. Provider adapters retain their session history. Providers can report full provisional text snapshots via `SBJAIProviderObservation.provisionalText`; only completed output becomes an authoritative conversational message. Custom providers are invoked through the same model/session lifecycle. Native adapters register tools per session and support explicit completed historical turns. Native autonomous text and guided answer responses stream. Guided tool decisions are dispatched only after completed generation. Custom providers may return a completed output without streaming. Unsupported wire input throws rather than being silently dropped. Session-scoped registration is represented by `SBJAIProviderSessionConfiguration`; the default compatibility implementation rejects nonempty tools and forwards instructions to the older factory. Provider observation callbacks optionally expose adapter-visible payloads and measurements. See [Model lifecycle](ModelLifecycle.md).

See [Architecture](Architecture.md) and [Design principles](DesignPrinciples.md) for ownership and normative behavior.

## Information Source access

```swift
// No application Information Source:
let conversational = SBJAssistant<Void>(host: .init())

// Type-only structural knowledge, no live values or execution:
let typeOnly = SBJAssistant(host: SBJAIHost(type: Character.self))

// Instance-backed integration:
let live = SBJAssistant(host: SBJAIHost(read: readDocument, commit: commitDocument))
```

The type-only initializer requires no instance, reader, commit closure or command handler. It cannot grant runtime access. The live initializer describes access to the root type and a host-owned document that may be temporarily unavailable. When structural communication is connected, the bridge must omit runtime tools and usage instructions from type-only sessions, and must not advertise usable runtime tools while a live document is unavailable. General, static-only and live structural sessions expose distinct capability sets on providers supporting structural tools. The actors also remain independently usable by the development inspector. See [Runtime Information Source](RuntimeInformationSource.md).

### Feedback and provisional observations

`SBJAssistant.feedback` stores explicit ratings by completed assistant message ID. `recordFeedback(_:messageID:)` and `deleteFeedback()` are available for custom presenters. The presentation manager exposes `feedbackTarget` and `recordFeedback(_:messageID:)` for the latest completed response, rejecting stale targets. `SBJAssistantDiagnostics` is the observable, opt-in sanitized diagnostic store; disabling collection clears it. `exportJSON()` produces a versioned event array. Ratings retain their existing JSON shape; diagnostics use a distinct export. When a technical audit is also shared, completed message IDs in its lifecycle events link ratings to the recorded conversation/turn or review and session configuration. `SBJAssistantEvent.provisionalTextChanged(String?)` reports snapshots to custom event consumers. Exhaustive event switches must handle the added case. See [Presentation](Presentation.md) and [Resource management](ResourceManagement.md).

## Tooling strategy selection (revision 5)

`SBJAIConfiguration(toolingStrategy: .specialized | .consolidated | .hybrid)` selects the native or opted-in custom-provider tool projection. The default for native providers is specialized. Existing custom providers without an explicit strategy continue to use the legacy declaration/reference contract. `.consolidated` is required for mixed atomic batches. The existing communication policy (`.autonomous` or `.guided`) independently selects the provider interaction mechanism.
