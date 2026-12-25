# Verification and resolution acceptance

Deterministic tests verify structural matching, candidate grouping/encoding, exact-path validation, capability gating, provider registration, budget decisions, session lifecycle and cancellation. Controlled-provider tests exercise native-style callbacks within a single response, including overlapping independent callbacks, cancellation and invalidation of queued callbacks, and an unmatched runtime member refined into an exact path and subsequent description. Native registration tests check profile creation, session property isolation and typed dispatch without inference. Watchdog and cancellation tests suspend the provider to verify that the caller returns, measurements survive and late results cannot enter the replacement conversation. Internal actor tests independently verify reads, typed writes, transactions and commands; those are not model acceptance.

Live Apple evaluations are opt-in; see the environment conditions on the tests in Tests/SBJStructuredAITests/Provider/Apple. Native token measurement, model behavior and latency must be tested on supported hardware. Controlled providers do not demonstrate model understanding.

## Native tool completion probe

The shared Xcode scheme defaults to the deterministic package test plan. Select [SBJStructuredAI-NativeTools.xctestplan](../SBJStructuredAI-NativeTools.xctestplan) and run the [native Apple tool completion suite](../Tests/SBJStructuredAITests/Provider/Apple/SBJNativeToolProbeTests.swift) separately on supported Apple hardware. Use the package-owned shared scheme; the plan selects the entire test target. The plan enables only the native probes among live evaluations; normal package and umbrella tests do not require inference.

Two synthetic evaluations use fresh native sessions: a direct reproduction of the keypath lookup failure and an ordinary warehouse-code lookup control. The latter is a different task and schema, not a single-variable comparison. Neither uses the assistant, bridge, semantic actor, DataDefinition or framework instructions. The fixture has a single obvious answer, so acceptance checks one appropriate invocation and a completed answer containing the actual result, rather than just successful callbacks. A small diagnostic call limit terminates repetition instead of waiting for native context exhaustion. Native transcript stages are logged separately from recorded callback activity because the transcript may roll back after an error.

Before bounding the reproducer, the original direct native tool returned evidence 76 times and then failed at 4,110 retained tokens (4,096-token capacity). A variant explicitly telling the model to report the resolved path instead of resolving it again returned evidence 85 times, cycling five argument combinations 17 times before failing at 4,112 tokens. Neither completed. In the full application, an audit also recorded a single successful callback followed by a watchdog timeout. These are distinct observations; do not infer that every stall is a repeated tool-call loop. The isolated controlled-provider timeout test passed on rerun.

Record the exact prompt, model/OS/SDK/hardware, native transcript stages, observed calls and arguments, final answer or error, and latency. Run the same cases in fresh sessions more than once; treat a successful run as evidence, not a guarantee. For comparison with the production route, retain the package audit and measure the actual registered context. See [Apple tool integration](AppleToolIntegration.md) for reference samples and review questions.

## Character application resolve milestone

Use the package defaults with an actual character loaded. Confirm the audit shows vocabulary registration, resolution scope and the expected native tools. No application configuration changes are required. Start fresh conversations for independent cases; repeat important cases after a reset to expose inconsistent behavior.

| Prompt or sequence | Acceptance |
| --- | --- |
| Resolve the key path for my HP. | Translate HP into the declared key; return the actual health path. |
| Resolve the path for my maximum HP. | Distinguish maximum from current or temporary health, or clarify if the vocabulary does not establish it. |
| Resolve HP in Health under Life. | Reordered or partial components can still lead to the intended path. |
| Resolve the path Character / Life / Health / Hit Points. | The actual root name may be normalized by semantics; substitute the real root name if different. |
| Find all paths with the key Health. | Return grounded candidates or indicate incomplete exploration; do not invent completeness. |
| Resolve the path for the quantity of [existing named item]. | Live member name and owning collection must occur in the same concrete path. |
| Resolve the quantity of [item name occurring under two owners], then specify one owner in the next turn. | Ask for necessary clarification or present alternatives; preserve dependent branches and refine correctly. |
| Resolve the path for ZzUnrecognizedStat. | Admit missing evidence, refine or ask; never fabricate an address. |
| Resolve the path for my level, then clarify which level if asked. | Where multiple plausible paths exist, do not select one solely by weight. |
| Describe the selected path. | Nomenclature and immediate child keys are grounded in exact-path evidence. |
| What is my current HP? | Resolution scope must not expose a value or claim a read occurred. |

Use fixture names and known expected paths from the character sheet, not the example placeholders literally. If there are no duplicate named items, make a fixture with duplicate names under different owners. Save the full audit for failed or stalled turns, including the preparation/resource block and all tool evidence. Record whether inference completed, returned a clarification, gave the wrong path, stalled before a tool, or stalled after evidence. A correct tool result without a completed model response is a partial pass only. Do not proceed to read/write acceptance until representative exact, alias, ambiguous, grouped, unknown and follow-up cases reliably complete.

### Batch 1 native profile acceptance

Run the deterministic plan first, including the concurrent dispatch and
session-property tests. Then opt in to the native completion plan: it includes
the original two standalone probes and a third probe that exercises the actual
native profile, session property, typed dispatch and lifecycle hooks. The latter
requires a completed answer and native tool call/output/response events; a
returned actor result alone is not acceptance. No claim is made that the
original repetition problem is solved by this migration.


### Batch 2 native completion and recovery acceptance

The deterministic plan covers the synthesis signal at the tool-call / repeated
evidence bounds, a hard rejection if an adapter still exceeds admission,
the execution gate's queued cancellation, one read-only context retry using
idle history reset, no reset for effect-capable context failure, and fallback
replacement for a provider that cannot reset history. On the OS 27 SDK,
native role restoration is tested without model inference.

Run the opt-in native tool evaluations on supported hardware to verify that
the dynamic mode change is consumed by Foundation Models after returning typed
evidence, synthesis completes, and the next user turn allows tools again.
Compare actual response usage and native transcript events. The deterministic
tests do not establish native model behavior, timing, or a token-cost improvement.

## Batch 4 native trajectory evaluation

The native tools plan also enables `SBJNativeTrajectoryTests` on SDK 27 with
Evaluations available. Apple's Evaluation.run() executes the dataset; the current test prints strict and completion metrics. These scores measure model behavior rather than deterministic semantic invariants. The fixture uses
production native schemas, profile, instruction composition and static actor,
with a compact YAML vocabulary. It does not exercise the full assistant bridge
or runtime document. The strict single-call servings case exposes repetition;
ambiguous and unknown requests permit exploration. Nonempty output is measured
separately and is not proof of semantic correctness. Inspect final answers for
clarification, absence claims and grounding. Natural-language argument matching
uses Apple's evaluator and may itself vary. The existing full assistant live
reports and continuity tests remain diagnostic, not substitutes for trajectory
scores. Run those separately for end-to-end continuity and bounded synthesis.
No production policy or default deterministic test behavior is changed.

Reference: https://developer.apple.com/documentation/evaluations/evaluating-tool-calling-behavior

Phase 6A: test canonical tool registration across resolution, read-only and full authority, direct typed write, atomic transform and absence of optional instruction examples.


The comparative native evaluation now compares required vocabulary, preferred vocabulary and discovery; internal structural projection tests remain independent.


## Phase 6E acceptance

After the deterministic plan passes, select `SBJStructuredAI-NativeAcceptance.xctestplan` in the package-owned shared scheme. Run on supported Apple hardware with the system model ready. The plan enables native probes, trajectory scoring, query, continuity, conversation, comparative disclosure (three repetitions), system lifecycle and a new isolated recipe mutation requiring host review. PCC remains opt-in separately. The default plan remains inference-free.

The mutation fixture must produce a pending review, perform zero commits before approval, and commit exactly once with servings equal to six after approval. It never accesses a real user document. The JSON mutation report records the pre-approval turn; the test assertions cover the approval outcome.

Collect the Xcode test result and `/tmp/sbj-structuredai-{query,continuity,conversation,comparative,mutation}.json` reports. Record hardware, OS, SDK, model availability and elapsed time. Inspect every comparative row for errors, evidence, answer correctness and unnecessary calls; the comparative test is diagnostic, not a quality gate. Compare with Batch 5 only using matched prompts, fixture, model and hardware; disclosure policies are not all equivalent across versions. Do not infer improvement from passing deterministic tests.

Manual acceptance still includes read-only value retrieval, denied mutations, atomic multi-operation transformations, ambiguous runtime members, resource exhaustion and recovery, and the character application cases above. Record pass/fail/not run per case; a skipped native test is not a pass. Do not close Phase 6 until native results and remaining failures have been reviewed.

## Phase 6E.1 read-only acceptance

Select `SBJStructuredAI-NativeReadOnly.xctestplan` in the package-owned shared scheme. It enables `SBJ_RUN_LIVE_READ_TESTS` and disables mutation and direct synthetic tool probes; the original native acceptance plan remains available for those diagnostics. The new `/tmp/sbj-structuredai-read.json` report includes per-case answers, tool requests, evidence, errors, elapsed time and registration audit. Scalar and follow-up answers use a numeric marker (not a complete semantic evaluator); optional, collection and unknown answers require manual semantic review. The trajectory scores remain visible as model-behavior diagnostics. Native execution must be performed on a supported Apple system.

### 6E.1 corrective batch
Revision 23 / tooling 14: semantic member discovery is explicit. Read-only acceptance now includes a nested main-ingredient quantity and dictionary membership. Collection-name questions require describe rather than read; all expected name markers must appear. The nested read must target Ingredients / Olive oil / Quantity. Marker checks remain proxies, not full semantic grading. The comparative ambiguity and participant tests remain diagnostic/strict as before; do not infer that the failures are fixed.

### Test plan selection (6E.1 corrective 2)
All four plans select the entire test target. Environment traits, not fragile suite selection lists, enable native inference. The deterministic plan disables all live gates; NativeReadOnly enables read, query, continuity, conversation, comparative, trajectories and local lifecycle, but not mutation, PCC or synthetic probes. NativeAcceptance additionally enables mutation and probes. NativeTools enables probes and trajectories only (deterministic tests also run). The package-owned shared scheme references all four plans. Preserve `.swiftpm/xcode/xcshareddata/xcschemes/` when replacing the package. A separate host workspace scheme is not included. No individual test selection is needed.

Read regression: see [Development status](DevelopmentStatus.md). The nested read assertion accepts the exact member or quantity leaf and supplementary unit reads, rejecting broad or unrelated paths.


## Mutation implementation acceptance

Run the existing **plans**, not ad hoc selections. Keep the complete target and explicit environment gates.

| Plan (package-owned scheme) | Expectation |
| --- | --- |
| `SBJStructuredAI.xctestplan` | All deterministic tests pass, including malformed arguments, exact address admission, semantic delegation, capabilities, precheck, review, stale revision, bounded execution and receipts. Never require native inference. |
| `SBJStructuredAI-NativeReadOnly.xctestplan` | Regression on the stable resolve/describe/read behavior; inspect per-scenario correctness, ambiguity, completion, call counts and resource results. No mutation registration in the read-only scope. |
| `SBJStructuredAI-NativeTools.xctestplan` | Isolated native probes and trajectories, including strict call count and typed evidence. A repeat or excessiveToolCalls is a recorded inference/operational failure, not necessarily a structural defect. |
| `SBJStructuredAI-NativeAcceptance.xctestplan` | End-to-end native effectiveness and execution safety after compact registration fits; review and live mode cases belong here using shared fixtures. The existing structural fixture verifies pending review and commit; nativeProspectiveOverlay reports simulated oven setter calls, requested value and outcome in /tmp/sbj-structuredai-prospective.json (or SBJ_PROSPECTIVE_REPORT). |

The first implementation stage must also compare measured aggregate registration against the unchanged read-only baseline with actual vocabulary and enough context for representative exchanges. Record model/OS/SDK/hardware, prompt, policy, revisions and native audit. Classify registration rejection (no inference), invalid native arguments, selection/clarification/evidence errors, extra calls, completion failures, timeouts and actual execution errors separately.

Deterministic safety is a zero-tolerance contract: malformed/unsupported/stale requests do not mutate; host review cannot be bypassed; failed property constraints or owner prospective precheck cause zero setter calls; a valid live request sets once for that accepted operation; an applied receipt is not physical feedback; structural validation/review/atomic commit and indeterminate protection are preserved. Exercise typed decoding and controlled provider callbacks without relying on native inference. A native run that requests the wrong operation or never requests a valid mutation is an effectiveness failure even when the model was safely prevented from changing the object.

Native success is probabilistic. The direct probes still assert exact call trajectories, and a live mutation without a proposal is an asserted failure in the existing test. Retain these observations and their distinction from deterministic correctness; do not lower assertions merely to get a green report, or change the semantic model to force one inference trajectory. Report counts and denominators per scenario over repeated matched runs, including extra calls and operational failures. No statistical threshold is yet agreed; define the threshold, repetitions and representative scenario mix prior to a release-quality comparison, not in response to a bad run. A correct answer from an unsafe execution is never acceptable. See [Semantic interaction design](SemanticInteractionDesign.md).

Manual user acceptance after each implemented capability, not additional application-level test targets:

- Character application: unchanged default detached structural transaction; valid assignment creates review, rejection preserves the document, approval commits the exact candidate. Invalid full invariants do not commit.
- IoTExplorer: its generic editor and AI use the same model graph and property overlay. Discover the named device and its power property; attempt an invalid power assignment (precheck rejects without invoking the setter), request valid 100% (setter is called without review) and separately read actual feedback. Test uncertainty/disconnection without equating setter return with hardware confirmation. The audited IoT host instead declares a writable Connected Boolean and uses a prospective setter for connection changes. Test that route; only test invoke where the application actually declares an external command and connects a command handler. No special app tool. Observe the actual device behavior in a safe controlled environment. Compare the UI/Editor and AI paths rather than adding IoTExplorer tests.

No native feasibility results for the replacement mutation representation have yet been established. The new deterministic test cases establish expected contracts, not passing results. Do not advance to broader registration until the first stage's deterministic and measured native gates have been reviewed.
