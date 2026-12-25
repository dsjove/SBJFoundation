# Development status — compact mutation implementation

The read-only milestone is the regression baseline. The reviewed package snapshot combines the design-cleanup package with the later prospective-transaction source changes, and the semantic package with its property-overlay and dynamic prospective changes. The historical registration audit used instructions/tooling/audit revisions 29/19/12; the replacement source is 30/20/12. Source constants remain authoritative. The user reports the foundational, Editor and AI deterministic tests passing in the working project; this documentation review has not rerun them, compiled the package, or inspected a newer local checkout. The compact replacement is implemented in this delivery. Compilation, deterministic regression and native feasibility remain unverified.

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

The current source implements the compact mutation route, with deterministic test additions and a native prospective fixture. See [Mutation direction](MutationDirection.md) for the implemented inventory and [Apple tool integration](AppleToolIntegration.md) for the remaining dynamic schema investigation. No new native occupancy measurements or test pass results are claimed.

## Test scheme ownership

Keep the package-owned shared scheme and four target-wide plans. The deterministic plan remains the default; NativeReadOnly is the read regression plan. NativeTools and NativeAcceptance are opt-in, with actual Apple hardware/model required. See [Testing](Testing.md) for plan purposes and acceptance.
