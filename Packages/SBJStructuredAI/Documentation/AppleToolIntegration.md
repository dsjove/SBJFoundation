# Designing tools for Apple Foundation Models

This is the maintainer's guide to the Apple adapter. It explains how Apple expects tools to participate in inference, identifies the choices in our implementation that need evaluation, and provides starting points for developers reviewing the integration. The executable instructions and native argument guides remain in source; see [Instruction contract](InstructionContract.md) for their ownership and [Testing](Testing.md) for acceptance. Apple recommendations below are not guarantees of model behavior, and proposed changes are not implemented features.

## The native calling contract

A native `Tool` is part of the session's model context, not a Swift function the application directly selects on the model's behalf. Foundation Models presents the tool definitions, generates arguments, invokes the Swift callback, records the returned evidence in the transcript and may generate another call or the final answer. A single request can involve multiple calls, including dependent calls and parallel calls. The model decides whether a call is useful in ordinary autonomous mode. A successful callback proves that our code returned an output, not that the model finished its task. See [Apple's Tool protocol](https://developer.apple.com/documentation/foundationmodels/tool), [Expanding generation with tool calling](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling), and the [WWDC25 deep dive, 18:10 onward](https://developer.apple.com/videos/play/wwdc2025/301/?time=1090).

Our `resolve` and `describe` tools therefore expose complementary runtime capabilities, not steps the model must always execute. The model owns the language interpretation and discovery dialogue. It may report a satisfactory path, inspect an exact candidate, refine incomplete evidence, or ask the user to clarify. A tool result is data, not a new developer instruction or permission to act. The semantic resolver knows the application structure but does not interpret prose. See [Resolved-path communication](CommunicationLanguage.md).

## Model-facing tool design

| Apple guidance / source | Implication for SBJStructuredAI |
| --- | --- |
| Use identifiable action-oriented names and concise purpose descriptions, avoiding abbreviations and implementation details ([WWDC25 deep dive](https://developer.apple.com/videos/play/wwdc2025/301/?time=1127)). | The neutral names and descriptions in [SBJPathTools.swift](../Sources/SBJStructuredAI/Communication/Tools/SBJPathTools.swift) are projected into native registration. The current single verbs are succinct but may under-specify the object of the action. Evaluate more specific names (e.g. `resolveKeyPath` and `describeKeyPath`) as a coherent contract change, not an adapter-only alias. |
| Use typed generated arguments and small property guides to communicate meaning; use constraints for legal values ([guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation), [Generable](https://developer.apple.com/documentation/foundationmodels/generable)). | [SBJApplePathTools.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJApplePathTools.swift) contains the native argument guides. The approximate-key array is simple; exact paths, optional discriminators and composite string operands are more complex. Review whether a simpler typed representation can express the same semantic distinctions without increasing schema size. Do not mistake syntactically valid arguments for a correct or authorized target. |
| Keep registration small; Apple suggests roughly three to five tools at most and terse descriptions/guide text ([TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window), [Managing the context window](https://developer.apple.com/documentation/foundationmodels/managing-the-context-window)). | Default discovery exposes two tools, within that guidance. Broader scopes may need a different projection; fewer tools is not necessarily easier if their schemas become complex. Compare actual native registration tokens, argument correctness and completion rates before changing consolidation. |
| Call a tool directly if software already knows the result is always needed ([TN3193](https://developer.apple.com/documentation/technotes/tn3193-managing-the-on-device-foundation-model-s-context-window)). | DataDefinition is relevant static vocabulary already supplied in initial context; do not turn it into a mandatory runtime tool call. Live document information remains on demand because the user's intent determines what is needed. |
| Output may be text or model-representable structured content ([Tool](https://developer.apple.com/documentation/foundationmodels/tool), [Expanding generation](https://developer.apple.com/documentation/foundationmodels/expanding-generation-with-tool-calling)). | Our adapters return compact projected YAML as a String. This is a supported output type, not an Apple recommendation for YAML. A structured or different text representation is a legitimate evaluation candidate; preserve equivalent evidence, including completeness and ambiguity, rather than comparing outputs of different meaning. |
| These calls may run concurrently ([Tool](https://developer.apple.com/documentation/foundationmodels/tool)). | The bridge currently rejects overlapping callbacks to protect turn accounting and transaction ordering. Main-actor isolation alone does not prevent async reentrancy. This is an integration constraint worth reviewing with a multi-call evaluation, not evidence that the observed single-callback stall is caused by concurrency. |

In the source, keep **native argument guides** next to the generated properties, tool purpose next to the neutral definition, and cross-tool coordination in the session instructions. Generated property names and constraints themselves carry meaning. Avoid duplicating their entire schema in the surrounding instructions.

Apple's [prompt design session](https://developer.apple.com/videos/play/wwdc2025/248/) recommends focused tasks and evaluating a small number of representative examples when necessary. Our application supports open-ended dialogue rather than a single fixed task; this makes capability scoping and good evidence especially important. Do not conflate instruction roles, developer-owned domain guidance, user prompts and runtime tool results. The package's optional examples are an evaluation variable, not a substitute for required semantics.

## Session orchestration and diagnostics

[SBJAppleAIProvider.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleAIProvider.swift) owns native registration and token measurements. [SBJAppleAIProviderSession.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleAIProviderSession.swift) owns invocation, streaming or non-streaming completion and the actual provider-facing input. [SBJAppleStructuralTools.swift](../Sources/SBJStructuredAI/Provider/Apple/SBJAppleStructuralTools.swift) forwards native callbacks through the active bridge. The neutral bridge owns validation, repeat limits, evidence budgets and dispatch. Guided mode uses a constrained decision schema and application-controlled continuation; it is not Apple's native autonomous tool mode.

Apple's macOS/iOS 27 [agentic session](https://developer.apple.com/videos/play/wwdc2026/242/) adds useful control mechanisms to investigate before introducing custom orchestration:

- Tool calling mode in generation options or dynamic profiles: allowed (normal autonomous choice), disallowed (answer without tools) and required (tool-only generation until the workflow terminates). Required is not an appropriate global default for conversational discovery; it needs an explicit exit condition.
- Dynamic profiles can vary the model, instructions and toolset during a session. This may offer a native mechanism for directing discovery versus synthesis without always constructing new sessions. It must still preserve user-driven clarification and host execution boundaries.
- Transcript error handling permits preserving partial history rather than rolling back a failed request. A preserved transcript must be repaired before reuse; the session must not be responding when edited. Do not replay effects or use provisional output as authoritative state.

None of these newer options is enabled by this guide. Verify exact SDK availability, semantics and cost before integrating them. In particular, do not assume a maximum response length is a bound on cumulative native callbacks; retain independent callback limits and a watchdog. See [Resource management](ResourceManagement.md).

For diagnosis, the Apple [transcript API](https://developer.apple.com/documentation/foundationmodels/transcript) records prompt, call, tool-output and final-response entries. Inspect those stages separately from the package audit: an audit callback-return event is not a native transcript output entry. Errors can roll back native transcript history, so preserve callback observations independently. Use Apple's [transcript and feedback guide](https://developer.apple.com/documentation/foundationmodels/inspecting-session-transcripts-and-reporting-model-feedback) and [Instruments session](https://developer.apple.com/videos/play/wwdc2026/243/) for profiling the native request and reporting a synthetic reproduction with no private character data.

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

The current integration has succeeded at individual stages, but end-to-end resolution is not yet reliable. In particular, a minimal direct Foundation Models keypath tool also repeatedly called itself after receiving a constant result, eventually exhausting the on-device context; completion wording alone did not stop it. This establishes an independent reproduction of repetition, not a proven SDK defect or a universal explanation for the application stalls.

We welcome developers' help evaluating these questions:

- Does a simple standalone lookup return its result and complete normally on the same OS/model? What differs from the keypath probe?
- Are tool names, purpose, native argument guides, argument shape and returned evidence independently discriminative enough to prevent needless calls? Which alternate designs have evidence of improved selection and completion?
- How does native transcript state differ between successful and failed calls? Are callbacks sequential or overlapping?
- Can native tool-calling modes or profiles support a bounded discovery-to-answer transition without taking language interpretation away from the LLM?
- Can we keep natural conversation working, preserve the large vocabulary, and reliably resolve exact, alias, ambiguous and runtime-member paths at the same time?

Use a synthetic fixture, a fresh session and controlled variants. Compare correct tool choice, argument grounding, evidence consumption, unnecessary calls, response completion, token occupancy and latency. Keep experiments out of production paths until a testable design decision is made.
