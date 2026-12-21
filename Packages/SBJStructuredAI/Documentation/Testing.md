# Verification and resolution acceptance

Deterministic tests verify structural matching, candidate grouping/encoding, exact-path validation, capability gating, provider registration, budget decisions, session lifecycle and cancellation. Controlled-provider tests exercise native-style callbacks within a single response and guided continuation through separate responses, including an unmatched runtime member refined into an exact path and subsequent description. Watchdog and cancellation tests suspend the provider to verify that the caller returns, measurements survive and late results cannot enter the replacement conversation. Internal actor tests independently verify reads, typed writes, transactions and commands; those are not model acceptance.

Live Apple evaluations are opt-in; see the environment conditions on the tests in Tests/SBJStructuredAITests/Provider/Apple. Native token measurement, model behavior and latency must be tested on supported hardware. Controlled providers do not demonstrate model understanding.

## Native tool completion probe

The shared Xcode scheme defaults to the deterministic package test plan. Select [SBJStructuredAI-NativeTools.xctestplan](../SBJStructuredAI-NativeTools.xctestplan) and run the [native Apple tool completion suite](../Tests/SBJStructuredAITests/Provider/Apple/SBJNativeToolProbeTests.swift) separately on supported Apple hardware. If Xcode does not retain the suite selection, select it directly in the Test Navigator. The plan enables only the native probes among live evaluations; normal package and umbrella tests do not require inference.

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
