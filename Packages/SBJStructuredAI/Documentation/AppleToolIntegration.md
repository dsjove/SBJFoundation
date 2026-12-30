# Designing tools for Apple Foundation Models

This is the maintainer's guide to the Apple adapter. It explains how Apple expects tools to participate in inference, identifies the choices in our implementation that need evaluation, and provides starting points for developers reviewing the integration. The executable instructions and native argument guides remain in source; see [Instruction contract](InstructionContract.md) for their ownership and [Testing](Testing.md) for acceptance. Apple recommendations below are not guarantees of model behavior, and proposed changes are not implemented features.

## The native calling contract

A native `Tool` is part of the session's model context, not a Swift function the application directly selects on the model's behalf. Foundation Models presents the tool definitions, generates arguments, invokes the Swift callback, records the returned evidence in the transcript and may generate another call or the final answer. A single request can involve multiple calls, including dependent calls and parallel calls. The model decides whether a call is useful in ordinary autonomous mode. A successful callback proves that our code returned an output, not that the model finished its task. See [Apple's Tool protocol](https://developer.apple.com/documentation/foundationmodels/tool), [Expanding generation with tool calling](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling), and the [WWDC25 deep dive, 18:10 onward](https://developer.apple.com/videos/play/wwdc2025/301/?time=1090).

Our `resolve`, `describe` and `read` tools expose complementary runtime capabilities, not steps the model must always execute. Resolve can supply enough evidence for a direct scalar write; describe and read are not mandatory preparation. The model owns the language interpretation and discovery dialogue. It may report a satisfactory path, inspect an exact candidate, refine incomplete evidence, or ask the user to clarify. A tool result is data, not a new developer instruction or permission to act. The semantic resolver knows the application structure but does not interpret prose. See [Resolved-path communication](CommunicationLanguage.md).

## Model-facing tool design

| Apple guidance / source | Implication for SBJStructuredAI |
| --- | --- |
| Use identifiable action-oriented names and concise purpose descriptions, avoiding abbreviations and implementation details ([WWDC25 deep dive](https://developer.apple.com/videos/play/wwdc2025/301/?time=1127)). | The neutral names and descriptions in [SBJPathTools.swift](../Sources/SBJStructuredAI/Communication/Tools/SBJPathTools.swift) are projected into native registration. The current single verbs are succinct but may under-specify the object of the action. Evaluate more specific names (e.g. `resolveKeyPath` and `describeKeyPath`) as a coherent contract change, not an adapter-only alias. |
| Use typed generated arguments and small property guides to communicate meaning; use constraints for legal values ([guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation), [Generable](https://developer.apple.com/documentation/foundationmodels/generable)). | [SBJApplePathTools.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJApplePathTools.swift) contains the native argument guides. The approximate-key array is simple; concrete paths use a small string/integer component union, and operation discriminators are retained only where needed. The recursively unrolled native write/transform operand family has been removed; see the investigation below. Do not mistake syntactically valid arguments for a correct or authorized target. |
| Keep registration small; Apple suggests roughly three to five tools at most and terse descriptions/guide text ([TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window), [Managing the context window](https://developer.apple.com/documentation/foundationmodels/managing-the-context-window)). | Default discovery exposes two tools, within that guidance. This is resource guidance, not an API-enforced limit. Keep the stable three read-side tools; compare compact mutation exposure rather than treating a four- or five-tool count as evidence of feasibility. Compare actual combined registration, argument correctness and completion rates. |
| Call a tool directly if software already knows the result is always needed ([TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window)). | DataDefinition is relevant static vocabulary already supplied in initial context; do not turn it into a mandatory runtime tool call. Live document information remains on demand because the user's intent determines what is needed. |
| Output may be text or model-representable structured content ([Tool](https://developer.apple.com/documentation/foundationmodels/tool), [Expanding generation](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling)). | The Apple adapter returns native GeneratedContent from the deterministic typed response tree; no YAML or embedded JSON text crosses the operational boundary. Preserve completeness and ambiguity. |
| These calls may run concurrently ([Tool](https://developer.apple.com/documentation/foundationmodels/tool)). | The bridge admits concurrent callbacks under existing call/argument limits, then serializes actor execution and evidence accounting. Main-actor isolation alone does not prevent async reentrancy. Cancellation and turn invalidation release queued calls. This corrects a contract mismatch, not a demonstrated cause of the earlier single-callback stall. |

In the source, keep **native argument guides** next to the generated properties, tool purpose next to the neutral definition, and cross-tool coordination in the session instructions. Generated property names and constraints themselves carry meaning. Avoid duplicating their entire schema in the surrounding instructions.

Apple's [prompt design session](https://developer.apple.com/videos/play/wwdc2025/248/) recommends focused tasks and evaluating a small number of representative examples when necessary. Our application supports open-ended dialogue rather than a single fixed task; this makes capability scoping and good evidence especially important. Do not conflate instruction roles, developer-owned domain guidance, user prompts and runtime tool results. The canonical instruction policy omits optional examples; evaluation may test examples separately from required semantics.

## Session orchestration and diagnostics

[SBJAppleAIProvider.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleAIProvider.swift) owns native registration and token measurements. [SBJAppleAIProviderSession.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleAIProviderSession.swift) owns invocation, streaming or non-streaming completion and the actual provider-facing input. [SBJAppleSessionProfile.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleSessionProfile.swift) defines the native dynamic profile, instructions, session property and tool lifecycle observations. The former activation-ID relay is deleted; tools access the typed turn context via the native session property. The neutral bridge owns validation, repeat limits, evidence budgets and dispatch. Foundation Models owns continuation; the application no longer simulates calls or generates guided decisions.

Apple's macOS/iOS 27 [agentic session](https://developer.apple.com/videos/play/wwdc2026/242/) provides native control mechanisms used by the current integration:

- Tool calling mode in generation options or dynamic profiles: allowed (normal autonomous choice), disallowed (answer without tools) and required (tool-only generation until the workflow terminates). Required is not an appropriate global default for conversational discovery; it needs an explicit exit condition.
- Dynamic profiles can vary the model, instructions and toolset during a session. The current profile changes only tool-calling mode, without replacing the registered tools. It must still preserve user-driven clarification and host execution boundaries.
- Transcript error handling permits preserving partial history rather than rolling back a failed request. A preserved transcript must be repaired before reuse; the session must not be responding when edited. Do not replay effects or use provisional output as authoritative state.

The native profile and session properties are now in use, with a stable instruction/tool prefix and native response-token configuration. The active turn requests synthesis when deterministic admission or repetition limits are reached, or review/indeterminate evidence requires user attention. The native profile switches from allowed to disallowed; no additional model request is issued. The profile explicitly reverts the transcript on error. Typed ToolCallError causes are unwrapped. Idle native history can be reset after a read-only context failure; restored conversation uses native prompt and response entries, not role labels embedded in prompt text. Verify actual SDK behavior and cost on supported hardware. In particular, do not assume a maximum response length is a bound on cumulative native callbacks; retain independent callback limits and a watchdog. See [Resource management](ResourceManagement.md).

For diagnosis, the Apple [transcript API](https://developer.apple.com/documentation/foundationmodels/transcript) records prompt, call, tool-output and final-response entries. Inspect those stages separately from the package audit: the profile observes native call/output events using Apple call IDs; actor dispatch retains its independent local exchange identity. Do not invent a one-to-one correlation of concurrent calls without native invocation identity at the Tool.call boundary. Errors can roll back native transcript history, so preserve callback observations independently. Use Apple's [transcript and feedback guide](https://developer.apple.com/documentation/foundationmodels/inspecting-session-transcripts-and-reporting-model-feedback) and [Instruments session](https://developer.apple.com/videos/play/wwdc2026/243/) for profiling the native request and reporting a synthetic reproduction with no private character data.

## Examples to review

These official samples and sessions are directly relevant reference implementations, not claims that our integration has been validated against them. Start with the first three, then compare more involved examples.

| Reference | What to study |
| --- | --- |
| [Expanding generation with tool calling](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling) | Bread database search; bounded retrieval arguments, session registration, output and call-graph inspection. |
| [Meet the Foundation Models framework, WWDC25](https://developer.apple.com/videos/play/wwdc2025/286/?time=688) | Weather lookup and multi-tool travel example, from instructions through final response. |
| [Deep dive, WWDC25](https://developer.apple.com/videos/play/wwdc2025/301/?time=1090) | Calendar and contact examples; naming, schema and concurrent calls. |
| [Adding intelligent app features with generative models](https://developer.apple.com/documentation/foundationmodels/adding-intelligent-app-features-with-generative-models) | MapKit landmark points-of-interest sample, category enum, count and runtime lookup. |
| [Code-along, WWDC25](https://developer.apple.com/videos/play/wwdc2025/259/?time=679) | Building that SwiftUI travel-planning flow, including profiling and streaming. |
| [Generate dynamic game content with guided generation and tools](https://developer.apple.com/documentation/foundationmodels/generate-dynamic-game-content-with-guided-generation-and-tools) | Stateful game conversation and EventKit-backed calendar lookup; useful comparison with a character-domain conversation. |
| [Meet with Apple: code along with Foundation Models](https://developer.apple.com/events/resources/code-along-205/) | Additional walkthrough and sample tool construction. |
| [Build agentic app experiences, WWDC26](https://developer.apple.com/videos/play/wwdc2026/242/) | Profiles, tool calling mode, bounded orchestration and transcript error policy. |
| [Evaluating tool-calling behavior](https://developer.apple.com/documentation/evaluations/evaluating-tool-calling-behavior) | Checking tool selection and arguments using a simulated lighting tool rather than hardware side effects. |
| [Book Tracker sample](https://developer.apple.com/documentation/evaluations/book-tracker-using-evaluations-to-evaluate-an-intelligent-feature?changes=l_3) | Repeatable evaluations in a complete SwiftUI application. |
| [Create robust evaluations for agentic apps, WWDC26](https://developer.apple.com/videos/play/wwdc2026/299/) | Expected tool trajectories, dataset design and comparing model behavior over versions. |
| [Debug and profile agentic app experiences, WWDC26](https://developer.apple.com/videos/play/wwdc2026/243/) | Instrumenting actual prompts, native call timing and control flow. |

## Review questions

The current integration has demonstrated end-to-end resolve/read behavior; its statistical reliability is not established. In particular, a minimal direct Foundation Models keypath tool also repeatedly called itself after receiving a constant result, eventually exhausting the on-device context; completion wording alone did not stop it. This establishes an independent reproduction of repetition, not a proven SDK defect or a universal explanation for the application stalls.

We welcome developers' help evaluating these questions:

- Does a simple standalone lookup return its result and complete normally on the same OS/model? What differs from the keypath probe?
- Are tool names, purpose, native argument guides, argument shape and returned evidence independently discriminative enough to prevent needless calls? Which alternate designs have evidence of improved selection and completion?
- How does native transcript state differ between successful and failed calls? Are callbacks sequential or overlapping?
- Does the implemented native synthesis transition stop further calls and retain sufficient evidence for a useful answer on each model?
- Can we keep natural conversation working, preserve the large vocabulary, and reliably resolve exact, alias, ambiguous and runtime-member paths at the same time?

Use a synthetic fixture, a fresh session and controlled variants. Compare correct tool choice, argument grounding, evidence consumption, unnecessary calls, response completion, token occupancy and latency. Keep experiments out of production paths until a testable design decision is made.

The native callback decodes each transformation directly from its original generated field map. The bridge budgets canonical evidence without asking the provider to construct and serialize a second native result. Only the returned response is converted to native GeneratedContent.


## Mutation representation investigation

The hard failure is measured registration context, not decoder capability. The historical oversized native schema builder used named definitions and unions to unfold arbitrary operands through depth 12, including scalar and compound alternatives at every level. Named references are already present; the evidence does not establish exponential reference expansion inside Apple. Both direct assignment and transform registered that family. The live-device audit demonstrates that a four-tool inventory still fails before inference (see [Development status](DevelopmentStatus.md)). A smaller depth, smaller reserve, dropping vocabulary, changing wording or adding tools while keeping that family is not a design solution.

### What Apple's APIs establish

- [DynamicGenerationSchema](https://developer.apple.com/documentation/foundationmodels/dynamicgenerationschema) supports runtime-built schemas with named dependencies, object properties and unions; [GenerationSchema](https://developer.apple.com/documentation/foundationmodels/generationschema) validates the generated representation. The current adapter already uses these APIs and native GeneratedContent. They do not eliminate schema context cost or establish domain validity.
- [Tool calling](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling) uses guided generation for arguments and supports structured output. [TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window) recommends limiting descriptions, guides and tool choices to conserve context. The tool definition and returned evidence both contribute to occupancy. A schema passed to native registration is not merely a compiled grammar invisible to the model.
- [Composing dynamic sessions](https://developer.apple.com/documentation/foundationmodels/composing-dynamic-sessions-with-instructions-and-profiles) documents state-dependent changes to tools, instructions and model configuration. This makes destination-specific exposure worth evaluating for complex operations, but does not establish safe in-flight replacement of an already generated tool argument schema or the cost of repeated transitions. Retain the native session and its profile where compatible; do not add an application-controlled call router.
- The [schema-guided response API](https://developer.apple.com/documentation/foundationmodels/languagemodelsession/respond%28to%3Aschema%3Aoptions%3Acontextoptions%3Ametadata%3A%29) generates a native structured response for a specified schema. This is not itself a tool call, and its existence does not establish safe reentrant use inside a tool callback. Do not adopt a second response loop, simulated tools or disabled schema disclosure as a shortcut.

### Candidate comparison (design only)

| Candidate | Benefit | Decision / investigation |
| --- | --- | --- |
| One compact nonrecursive typed scalar argument on exact write | Existing registration shape and dispatch; independent of destination graph size | Implemented candidate: one value with native primitive kinds, no tagged type variants, explicit null and precision-preserving exact literals. Compare measured registration with the previous baseline. No arbitrary optional fields forming a hidden recursive grammar. |
| Small address-only ownership variants | No value schema required for remove/move or declared-default insertion | Evaluate after scalar route; consolidate only when native selection and constraints remain clear. |
| Runtime-built schema from selected destination declaration | Generates only the particular supported compound shape or method arguments | Later investigation: bounded depth, fields, elements and budget of this declared target, construction authority and exact path/revision binding; remove or replace exposure after use. No complete catalog injection. |
| Fewer but more complex universal tools | Lower tool count | Rejected when it recreates arbitrary depth-unrolled value generation or an opaque textual operand. |

The current scalar contract admits only native Boolean, string, finite number and null. It does not enumerate Swift types. The native number carrier is Double, so precision-sensitive input must use an exact literal string; the destination-directed construction in Structure and Semantics interprets it (including numeric Decodable destinations). The adapter neither parses typed numeric strings nor guesses the destination's encoding. A read value's canonical representation, notably date, measurement or compound values, is not itself a native write contract. Evaluate any additional construction need at the owning destination boundary, rather than adding type-specific native variants. Prospective assignment recognizes explicitly declared Sendable string scalar destinations using the actual metatype, in addition to built-in dispatch. The model sees a native string and on-demand destination format; no vendor-specific generation schema is added. Other unsupported types retain the existing structural capability limitation.

### Native feasibility gate

Use a preparation-only diagnostic and then fresh native sessions against the same fixture, model, hardware, OS/SDK, prompt and static vocabulary policy. Compare (a) existing read-only registration and (b) that registration plus the compact mutation candidate in each effective scope. Record the actual aggregate native registration transcript, tool-array and instruction counts and measured capacity, prompt and reserves (not summed individual schema estimates); log actual response usage, callback count, evidence, completion and latency. A tool-count limit or a positive initial headroom alone is not sufficient: representative resolve/describe/write/feedback dialogue and subsequent turns must fit without context exhaustion. Compare a fifth tool only when its purpose warrants it. Do not discard required vocabulary or shrink resource guards to make the comparison pass.

When investigating dynamic profile transitions, use a side-effect-free fixture and the SDK's native hooks, compare before/after registered schemas and observed transcript occupancy, confirm what is visible on the next generation and whether the original exact target and revision remain valid. Test competing/overlapping callbacks, cancellation, stale target, unrepresentable generation and session restoration. Never invoke an operation from a partial generated value, during schema preparation, or by replaying an effect-capable turn. Leave the feature unavailable if a bounded native route has not been established.

See [Mutation direction](MutationDirection.md) for the semantic operation contract and order of delivery. No prototypes or token measurements for replacement candidates have yet been performed.

## Observing native tool decisions

The native profile records each observed tool call ID, name, and SDK-disclosed
[tool call metadata](https://developer.apple.com/documentation/foundationmodels/transcript/toolcall/metadata).
It also observes [reasoning entries](https://developer.apple.com/documentation/foundationmodels/transcript/reasoning)
exposed by the SDK in the current prompt's history, deduplicated by entry ID.
These observations stay in the existing local technical audit, not the model's
instructions, evidence, feedback diagnostics or replayed conversation.
Metadata may be empty and reasoning entries may not be available; neither
establishes why a particular tool was chosen. Record absence rather than
generating an explanation. Error rollback and callback ordering can limit
what is observed. No extra inference, model interrogation, reasoning-mode
change or tool-selection rule is introduced. Treat exported technical audits
as potentially sensitive, as with existing prompt and tool data.
