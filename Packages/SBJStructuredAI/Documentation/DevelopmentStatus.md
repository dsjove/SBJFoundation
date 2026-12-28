# Development status — compact mutation implementation

The read-only milestone is the regression baseline. The reviewed package snapshot combines the design-cleanup package with the later prospective-transaction source changes, and the semantic package with its property-overlay and dynamic prospective changes. The historical registration audit used instructions/tooling/audit revisions 29/19/12; the replacement source is 30/20/12. Source constants remain authoritative. The user reports the foundational, Editor and AI deterministic tests passing in the working project, including the failure-path audit changes. The December 28, 2026 native fixture reports below establish compact registration feasibility for the tested recipe fixtures. Application acceptance remains unverified. This documentation update did not compile or run tests.

## Current primitive mutation boundary

The earlier nonrecursive but tagged scalar compromise still registered a variant for every value category. Native write now exposes an exact path and one primitive value; transform and invoke share the same scalar projection. The adapter preserves string literals, finite numbers, Boolean and null directly and leaves destination-directed construction to the foundational layers. Typed read and receipt evidence, registration capability gating, review and prospective execution are unchanged. The historical measurements below contextualize the recursive registration problem; current measurements are recorded separately for the replacement.

## Evidence

The earlier native read report completed eight scenarios, including nested quantity/unit and dictionary membership. The nested trajectory resolved Ingredients, described it, then read the exact Olive oil member object; an exact member read can be appropriate evidence, not a broad collection read. This is evidence of functionality, not a reliability estimate. Preserve resolution grouping, completeness, address validity, summary/atomic distinctions and narrow read scope. Native variation is classified separately from deterministic regressions; see [Testing](Testing.md).

Native full registration previously measured 35,458 tokens against a 4,096-token context. A subsequent IoT audit (provided as Pasted text(1).txt) shows the narrower prospective full scope at revisions 29/19/12:

| Measured field | Tokens/count |
| --- | ---: |
| Context capacity | 4,096 |
| Registered tools | 4 |
| Native instructions | 983 |
| Native tool array | 17,222 |
| Combined registration transcript | 18,159 |
| User prompt | 10 |
| Response/initial reserve | 128 |
| Initial total required | 18,297 |
| Initial headroom | -14,201 |

Preparation rejected that registration before creating a session or attempting inference. The counts of components are not additive token estimates. The cause demonstrably lies in registration feasibility, not a live-device precheck failure, resolver trajectory, or a shortage of descriptive prompt text. The five-tool historical measurement is not a matched A/B comparison with the four-tool audit.

## Historical conflicts and implementation dispositions

| Owning source / contract | Conflict or gap | Required disposition |
| --- | --- | --- |
| `Provider/Apple/SBJApplePathTools.swift` / [Mutation direction](MutationDirection.md) | Both write and transform build depth-indexed `Value_0...Value_12` alternatives despite the prior roadmap rejecting this approach. Even omitting transform does not fit. | Removed native recursive registration and decoder; internal typed values and structural budgets are unchanged. |
| `Communication/Tools/SBJPathTools.swift`, bridge and path instructions | Full structural scope registers write and transform; prospective filters transform but shares the same oversized write. Full scope is a ceiling, not evidence of usable registration or universal operation support. | Registration, validation, dispatch and instructions use the bounded scalar tools. Arbitrary native composite construction is deferred. |
| `SBJPathExchange.swift`, catalog / [semantic projection](../../SBJStructuredSemantics/Documentation/SemanticProjection.md) | Concrete resolved declaration evidence exposes projected type name/optionality/writability/atomicity; it is not a complete construction, method, constraint or per-alternative schema. The overlay type is correctly projected, but the implementation reports optional depth zero for overlays (read feedback absence is separate). | Preserve current read/resolve model. For later mutation needs, determine exact missing destination metadata at the semantic boundary; never infer it from storage type names. |
| `SBJAIHost.swift`, `SBJRuntimeSchemaActor.stageProspectiveWrite` | Mode opt-in currently enables live assignment regardless of structural `mutationAuthorization` and `allowsEditing`; the semantic wrapper receives a constant automatic authorizer. This is different from the older guide's uniform policy description. The dynamic wrapper has a finite registered operand set; AI creates it without adding domain registrations. | Document the explicit live authority distinction. Confirm intended denial policy and supported operand types before extending it; do not silently apply structural review or claim arbitrary live operands are supported. |
| `SBJRuntimeSchemaActor` / [Document transactions](DocumentTransactions.md) | Internal command infrastructure exists but native tools do not invoke methods; an applied prospective setter is not dispatch acknowledgment. | Live assignment remains separate; conditional invoke uses the existing command lifecycle and explicit method disclosure. |
| `SBJNativeTrajectoryTests`, `SBJNativeToolProbeTests`, live acceptance / [Testing](Testing.md) | Trajectory metrics are now printed; direct probes and end-to-end mutation still have assertions that depend on inference. The old perfect-trajectory gate and still-active exact-call assertions cannot be described as deterministic semantic guarantees. | Keep diagnostic failures visible, preserve deterministic hard requirements, repeat scenarios. Establish acceptance criteria before modifying tests, not after observing a failure. |

The current source implements the compact mutation route, with deterministic test additions and a native prospective fixture. See [Mutation direction](MutationDirection.md) for the implemented inventory and [Apple tool integration](AppleToolIntegration.md) for the remaining dynamic schema investigation. Current native measurements and user-reported deterministic results are recorded below; no independent compilation or app acceptance is claimed.

## Test scheme ownership

Keep the package-owned shared scheme and four target-wide plans. The deterministic plan remains the default; NativeReadOnly is the read regression plan. NativeTools and NativeAcceptance are opt-in diagnostic plans, with actual Apple hardware/model required. Do not require perfect synthetic native results before beginning application acceptance. See [Testing](Testing.md) for plan purposes and acceptance.


## Native diagnostic observations — December 28, 2026 (32/22/14)

Source: user-supplied Archive(3).zip with query, continuity, conversation,
comparative, read, mutation and prospective JSON reports, plus the user's
Xcode failure summary. The reports contain 40 scenario records; 39 completed
without a reported error and one timed out. This is not a semantic success
rate, and the count excludes the standalone native probe runs and trajectory
evaluations not included in those JSON files. Hardware/model build details
were not supplied. Reported instruction/tooling/audit revisions are 32/22/14.

| Case | Observation | Classification and disposition |
| --- | --- | --- |
| nativeToolProbe | User reports exceeded two-minute test allowance. Direct native synthetic tool always returns a fixed path; it has no bridge/resolver. | Native completion diagnostic; root cause not established. Preserve reproducer and timeout; do not change resolver. |
| nativeProfileRoutesTypedEvidence | User reports excessiveToolCalls, generated by the probe after five permitted callbacks. Uses production native adapter/profile with fixed synthetic evidence, not the production actor or resource bridge. | Native repetition diagnostic; evidence may be returned but completion fails. Retain for targeted investigation; not app acceptance gate. |
| systemResolve | 121.7 s, turnTimeout. One resolve request with ["Servings"]; complete fullMatch, exact path, Int, 232 canonical evidence bytes. Audit shows actor response, typed evidence ready, and native tool output, then watchdog invalidation. No completed answer. Registration 1,169 tokens, initial headroom 2,785. | Post-tool native continuation failure. No evidence of resolver, admission or context-limit failure. Watchdog bounded the assistant turn; root cause of native delay unknown. No change to semantic model or timeout based on this run alone. |
| comparative | 18/18 completed without error; all expected evidence and answer markers observed. Discovery asked clarification on three quantity prompts; some vocabulary responses selected one of several candidate paths. | Markers do not establish semantic correctness or completeness. Examine ambiguity handling in app conversations. |
| read | Eight completed; scalar 4, follow-up 4 with no new tool call, optional absent, collection/nested/dictionary results grounded, unknown denied and general question answered. | Positive fixture evidence; follow-up without a new read is not automatically failure, but current/stale live values require current evidence. |
| continuity and conversation | 11 completed. Conversation answer mentioning Morgan reversed the requested naming roles despite matching its marker. | Example of a model-quality failure missed by keyword grading. |
| nativeWriteRequiresHostReview | Completed in 14.1 s; resolve, read, write with literal "6"; awaitingReview receipt. | Review staging observed. JSON is pre-approval; user-reported test results, not this report, cover approval and exact commit. |
| nativeProspectiveOverlay | Completed in 7.7 s; resolve, read, write at Oven Temperature; applied receipt. The prior read reports projectionUnavailable and exposes observed/target children. | Prospective assignment evidence, not hardware feedback or proof of a usable logical read. Verify overlay and feedback semantics in IoTExplorer; distinguish missing feedback from projection/annotation defect. |

Measured native registration on the same report bundle (4,096-token context):

| Scope/fixture | Native tools | Tool registration tokens | Combined registration transcript tokens | Initial headroom tokens |
| --- | ---: | ---: | ---: | ---: |
| Resolution / recipe | 2 | 441 | 1,169 | 2,785 |
| Read-only / recipe | 3 | 620 | 1,354 | 2,605 |
| Full prospective / live cooking | 4 | 860 | 1,343 | 2,614 |
| Full reviewed / recipe | 5 | 1,984 | 2,820 | 1,139 |

These are observed measurements, not a matched comparison of different
applications or disclosure configurations. The old prospective IoT number
of 18,159 tokens and the current live-cooking number of 1,343 tokens are
different domain configurations. Both current mutation fixtures fit, but
actual IoTExplorer and Character registrations must still be checked.

Disposition: do not widen limits, remove strict probe assertions, or revise
resolution/read/write semantics solely to clear these native errors. Perform
real app user acceptance next using the scenarios in [Testing](Testing.md).
Retain the probes for purposeful provider investigations; no further native
fixture run is required merely to obtain a green report before testing the app.

## IoTExplorer application acceptance — December 28, 2026 (32/22/14)

The supplied technical audit of `set hello motor to 100` recorded four
calls, then context exhaustion with no write and no completed response.
The initial registration occupied 1,853 tokens, with 2,106 tokens of initial
headroom under the 4,096-token context capacity. The first resolution included
the operation value as a target key; the refinement resolved an exact writable
Double motor address.

| Interaction | Canonical evidence bytes |
| --- | ---: |
| resolve (motor, hello, 100) | 1,973 |
| resolve (motor) | 331 |
| describe (exact motor path) | 2,168 |
| read (exact motor path) | 2,413 |
| Total | 6,885 |

Canonical evidence bytes are not native transcript token measurements. The
provider reported 4,202 retained tokens against its 4,096-token capacity.
The trace does not disclose the model's reason for selecting describe or read.
Neither was necessary for this absolute assignment once the target and its
declared writable type were known. Resolution refinement remains legitimate.

Revision 33/23/15 addresses this observation by sharing the compact
string/integer exact path representation between native arguments and evidence,
clarifying selection of describe/read only when needed, and recording
SDK-disclosed native tool metadata and current-turn reasoning entries when
available. There is no change to traversal, resolution matching, transaction
authority, tool availability, context limits, or native probe assertions.
No new token measurement, completion rate or native behavior improvement has
yet been established. Repeat the application acceptance scenario on supported
hardware and compare its actual audit.
