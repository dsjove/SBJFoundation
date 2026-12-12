# Testing and evaluation

The normative [Design principles](DesignPrinciples.md) govern this implementation.

The reusable `SBJAIEvaluation` harness accepts application-defined retrieval cases and conversation cases. It does not run automatically, send evaluation data elsewhere, or change the production context policy. No new package dependency is required.

## Run on an Apple silicon Mac

Run the ordinary package tests first. Live benchmarks are deliberately disabled unless explicitly enabled, because they require an available Apple system model and model replies are nondeterministic.

```sh
SBJ_RUN_LIVE_EVALUATION=1 swift test --filter SBJAIEvaluationLiveTests
```

With Xcode, set `SBJ_RUN_LIVE_EVALUATION=1` in the test scheme's environment instead. Run the `SBJAIEvaluationLiveTests` suite. The test prints JSON records and summaries to the test console. It uses the canonical recipe sample supplied by SBJStructure in Debug builds. It compares lexical and hybrid retrieval and runs the independent cases plus a two-turn follow-up with each strategy. No model quality threshold is asserted: passing the benchmark means execution completed, not that every model reply was correct.

To additionally force complete-schema and six-root-outline context delivery:

```sh
SBJ_RUN_LIVE_EVALUATION=1 SBJ_EVALUATION_CONTEXTS=all swift test --filter SBJAIEvaluationLiveTests
```

This adds two context configurations for each matching strategy. A complete schema may exceed the model capacity; report this rather than excluding failed cases. Existing context recovery can still retry with reduced instructions, so inspect the `Context recovery` diagnostic and attempt numbers. The default policy remains `.automatic`. The forced modes deliberately bypass the usual preflight decision, only on explicitly configured inactive evaluation assistants. They do not change the application factory or normal execution path.

## Isolate slow loading or inference

Progress is written directly to standard error before snapshot construction, each retrieval case and each inference case, with a five-second heartbeat while asynchronous work is pending. The inference heartbeat includes assistant availability, responding and pending-proposal state. A timeout or unavailable inference stops the benchmark rather than repeating the failure for all cases.

Optional environment variables (alongside `SBJ_RUN_LIVE_EVALUATION=1`):

- `SBJ_EVALUATION_RETRIEVAL_ONLY=1`: skip LLM inference and model availability check.
- `SBJ_EVALUATION_STRATEGY=lexical` or `apple-sentence+lexical`: run one matching strategy.
- `SBJ_EVALUATION_CASE=direct` (or another inference case ID, or `followup`): run only that inference case; retrieval still runs first.

Without filters the suite runs the full comparison. The 90-second per-turn inference timeout is cooperative; it cannot interrupt a synchronous SDK call blocking the main actor. Standalone retrieval has no hard timeout. If progress stops entirely, pause the debugger and inspect the main thread and outstanding SDK work. Cancel the test before starting another live run.

## Use from another application

Construct a disposable assistant with the normal `SBJAIAvailability.makeAssistant` overload, a fixture snapshot, the real domain instructions and the provider/matching/encoding under evaluation. Do not reuse an active UI assistant or point the evaluation at a production document. For mutation cases enable editing and supply a commit operation that fails if invoked. The harness records proposals and rejects them; it never calls approve.

```swift
let item = SBJAIEvaluationCase(
    id: "coat-size",
    prompt: "What is the size of John's coat?",
    expectedTool: "readValue",
    expectedPath: ["Person", "person-001", "Jacket", "Size"],
    expectedAnswer: "Large",
    expectsProposal: false
)
let report = try await SBJAIEvaluation.run(
    item, assistant: disposableAssistant, timeout: .seconds(90)
)
let data = try JSONEncoder().encode(report)
```

`conversation` takes a sequence of dependent cases and retains the session between them. Stop on a transport/lifecycle failure. A completed but incorrectly answered turn is still retained so later turns can reveal downstream errors. Independent cases should use fresh assistants. An evaluation assistant is deactivated and context mode restored on exit, including cancellation.

`retrieval(index:cases:strategy:)` measures retrieval without an LLM; use `SBJSemanticReadSnapshot(instance: fixture).semanticIndex`. Expected paths are exact declaration templates. Multiple paths are accepted, and an empty list means an expected rejection. The summary excludes rejection cases from positive-query hit denominators. Compare both the whole expression and concept-only queries. Use `SBJAIRetrievalEvaluationSummary` and `SBJAIEvaluationSummary` for aggregate counts. Run several repetitions, identify provider, model/OS version and encoding, and distinguish warm from cold runs; current preparation time is excluded from standalone retrieval latency. Cache order may affect comparisons.

## Interpretation

- Retrieval: rank, candidate scores, hit@1/3/5, reciprocal rank, correct rejections and embedding evidence. A hybrid strategy name alone does not establish that embedding assets were available; candidate embedding values provide positive evidence, not a comprehensive asset check.
- Tool observations: attempt number, exact submitted key-path components (not a verified canonical location), arguments, outcome and latency. A `toolMatched` flag is a check of the requested tool and exact submitted path, not proof of a correct read or successful mutation. Alternative valid alias paths can fail exact matching. Review outcomes and final responses separately. A provider that does not expose observations is unmeasured, not zero calls.
- Answer checks are case-insensitive substrings only; they can accept incorrect prose or numbers. Nil means manual evaluation. Ambiguity, optional presence, nested counts, and language appropriateness should be manually reviewed when running these checks; model replies are not deterministic. No LLM judge is used.
- Proposal checks compare presence and, when supplied, the complete expected change receipt. Rejected proposals do not test approval/commit success. Existing transaction tests cover those separately. Do not interpret a rejection message as a successful write.
- Turn metrics capture question/prompt/retry token estimates when the provider reports them, pre-inference retrieval latency, candidates and actually injected hints. Existing diagnostics include context mode, model capacity and inference attempt durations. These are not total token usage or billing counts. Output and tool-token totals are not standardized by the backend interface.
- Summaries report the number of observed turns and measured prompt turns separately from the number of cases. A timeout, unavailable provider, or error is not a successful evaluation. Inspect tool counts per case to identify unnecessary calls; the harness does not attempt to decide the optimal plan automatically.
- JSON and diagnostics may include private document values, raw tool arguments, and prompts. Reports are local and should be exported only intentionally.

## Validation boundary

Deterministic tests cover rank calculations, negative queries, JSON round-trips, typed trace capture, scripted coordinator evaluation, conversation reuse and forced outline domain retention. The live benchmark is opt-in and is not an accuracy result until run on an eligible Mac. The harness measures behavior; it does not automatically tune matching weights or instructions.

## Paired retrieval and autonomous comparisons

Run the canonical recipe benchmark with both strategies and the automatic context policy first:

```sh
SBJ_RUN_LIVE_EVALUATION=1 \
SBJ_EVALUATION_REPORT=/tmp/sbj-evaluation.json \
swift test --filter SBJAIEvaluationLiveTests
```

The JSON report contains the raw retrieval and inference runs, requested configurations, OS version, and paired comparison. In Xcode, set the same environment variables (choose a writable absolute report path). An orderly failure also exports completed observations; a process kill or blocked SDK may prevent export. The output is written atomically and replaces an existing file at the supplied path. It is local and may contain private data if the harness is reused with another fixture.

`SBJ_EVALUATION_REPETITIONS=2` (1–10, default 1) repeats the benchmark with fresh independent assistants, alternating the order of strategies. Retrieval caches are not reset; this is not a cold-start comparison. Pairing requires the same repetition, strategy-independent case ID, inference prompt and context label. Use unique case IDs per run. Missing counterparts are counted, and requested case lists allow detection of work that never started. A single-strategy run deliberately has no paired results.

Assessment categories are `checksPassed`, `checksFailed`, `incompleteEvidence`, `executionFailed`, and `manualReview`. Passing automatic checks is not proof of semantic correctness. Inspect ambiguous, optional and nested cases manually and review actual answers and tool outcomes even when checks pass. Paired deltas are candidate minus baseline; missing measurements stay nil rather than being treated as zero. Timing and tool/token deltas for failed inference pairs are omitted. Context labels describe the requested policy, not necessarily the final delivered schema after recovery.

Start with the default configuration and inspect the report before enabling all contexts or repetitions. Empirical tuning requires measurements from the target model and representative documents. The reusable comparison types also accept results from application-defined cases or other providers; callers should use distinct strategy labels for configurations they wish to compare.

## Isolated guided tests

Use these suites to isolate structured interpretation from execution and answer synthesis:

| Environment flag (set to `1`) | Scope | Report path variable |
| --- | --- | --- |
| `SBJ_RUN_GUIDED_EVALUATION` | Declaration and operation interpretation | `SBJ_GUIDED_REPORT` |
| `SBJ_RUN_GUIDED_EXECUTION` | Bounded execution, resolution, evidence, proposals and synthesis | `SBJ_GUIDED_EXECUTION_REPORT` |

Both run in `SBJAIGuidedInterpretationLiveTests`. `SBJ_GUIDED_CASE` selects a single case. `SBJ_GUIDED_TYPED_MUTATION=1` enables experimental typed replacement extraction in the isolated execution suite. The production guided workflow uses the default combined interpretation. The cooperative 60-second execution deadline does not forcibly interrupt a blocked SDK call. Scripted tests independently exercise guided coordinator lifecycle, mutation safety and follow-up context.

## Comparative model and strategy evaluation

`SBJAIEvaluation.matrix(configurations:scenarios:repetitions:timeoutPerTurn:progress:checkpoint:)`
compares independently labeled model, reasoning, and matching configurations. A configuration
supplies a main-actor assistant factory; a scenario contains one or more turns. Supply a fresh
assistant and disposable document per scenario, with a commit operation that rejects every
attempt to persist. Turns in one scenario share the assistant. Proposals are captured and rejected,
never approved. The report includes planned and observed denominators, per-turn evidence and
checks, and configuration summaries. Configuration order reverses on even repetitions. Reports
are checkpointed after each scenario, including incomplete runs. Timeout stops further scenarios
because cancelled SDK calls may still unwind; other model errors/unavailability are recorded.

Enable `SBJ_RUN_COMPARATIVE_EVALUATION=1` in the shared Xcode test plan or environment to run `compareModelsAndReasoning()`. All live benchmarks are disabled in the supplied plan. It runs 16 independent expressions plus three conversations (eight
turns) for each of four system-model configurations: guided/autonomous × lexical/hybrid. The
unranked-synonym case suppresses retrieval for the original query, not model-initiated searches.
The default report is `/tmp/sbj-comparative.json`; override it with `SBJ_MATRIX_REPORT`. A full run can be lengthy. Keep the computer
awake: elapsed times include time spent suspended, and timeout checks are cooperative.

`SBJ_MATRIX_REPETITIONS` selects 1–10 repetitions (default 1); `SBJ_MATRIX_MATCHING` selects
`lexical`, `hybrid` or `both` (default both). Private Cloud Compute is not enabled by default;
`SBJ_MATRIX_ALLOW_PCC=1` explicitly opts in to the existing PCC backend in addition to the
system model. The fixture is synthetic but the PCC model can use cloud processing. The URL-based Core AI loader is not implemented; inject a compatible model or backend instead.
Other providers can supply a factory through the matrix API using `SBJAIAvailability` with an
injected native model or external backend. The benchmark itself does not download models.

The matrix checks native submitted tool paths and actual returned evidence against expected
snapshot output; equivalent alternative tool paths/sequences can require manual review. Guided
checks use the actual outcome, operation and resolved path, not simulated tool calls. Answer
checks are textual heuristics gated on execution and proposal correctness. The appended UI
evidence does not count as the generated answer. Evidence is also stored separately from conversational message text. Ambiguous-member answers require manual review.
Mutation checks require exact staged change summaries; rejected proposal follow-up reads the
unchanged document. The report distinguishes unavailable/omitted turns from observed failures.

Apple adapters record host-visible `respond` invocations and durations when an evaluation is
active, including pending calls on timeout. Counts are not internal inference-step counts.
Prompt/instruction tokens are recorded where the existing guided preflight measures them;
missing counts are not zero. Native prompt estimates remain in existing turn metrics. Output
tokens and full provider-internal token consumption are not exposed by this instrumentation.
No model quality threshold fails the test. Deterministic regression tests separately check the
runner, denominators and separation of actual evidence from synthesis.

## Evaluating semantic methods

Provider-independent regression tests use the canonical recipe sample to exercise discovery, typed argument decoding, nested receiver selection, authorization, previews and proposal approval. Use `guidedSemanticIndex` for method retrieval experiments; the ordinary property index and existing autonomous benchmarks do not invoke methods. Method execution is denied by default. A live method evaluation must explicitly authorize only isolated, deterministic, reviewable sample operations. Do not grant broad invocation permission to an arbitrary document model merely to run a benchmark. Compare actual returned evidence and staged changes separately from model interpretation.

Evaluate interpretation accuracy separately from host conformance. A structurally valid but semantically wrong selection is a model/representation evaluation finding. A generated explanation is not proof of execution; compare it with the host result, resolved address and disposition.

## Responsibility-boundary regression criteria

Keep actor contract tests separate from live model comprehension. For scripted decisions, verify empty retrieval permits root discovery; an unrelated but structurally valid model selection is executed or denied under the ordinary contract; incompatible operations receive structural diagnostics; and historical addresses remain selectable after fresh hints and recovery expansion under a constrained projection. Verify actual provider-visible rows, not merely host candidates. Exercise full and reduced native instructions and guided/member instruction representations for the common workflow contract. These are required regression criteria, not a claim that all such tests currently exist or pass.

For live evaluation, compare explicit references and follow-ups across providers and with automatic hints omitted where the harness supports it. Record whether the model had the necessary address, whether it requested discovery, its selected operation and address, and the actor outcome separately. Do not treat denial as incorrect intent or a correct typed read as proof of semantic comprehension. Do not repair a live inference failure with host-side pronoun binding or domain-specific heuristics. See [Adherence review](AdherenceReview.md).

## Instruction regression evaluation

The instruction contract tests check composition and operation coverage; they do not establish model comprehension. Compare repeated live runs of the same conversation with the previous source fingerprint and the revised instructions, with retrieval configuration, provider and document held fixed. Record raw action, row ID, arguments, resolved path and actual outcome. Include explicit scalar reads and edits, follow-up edits, descriptions, optional presence, collection counts and lists, discovery pagination, hypothetical computations, each available method intent, denial and clarification. Test native collection operations separately. Confirm proposals using the existing human workflow; automated evaluations reject staged candidates. A read with a supplied replacement is a protocol inconsistency; record the raw output even if a provider adapter currently discards the argument. Do not treat a successful read as evidence that an edit was proposed. Check actual prompt and schema token budget before claiming an instruction improvement.


## Comparing communication across model releases

Use the retained communication audit rather than only failed-turn logs or the final answer. Export one comparable conversation for each provider/model release with identical application inputs, structure, matching strategy, reasoning strategy and resource limits. Record the actual model identity externally when the provider does not expose it. Review successful and unsuccessful turns: actual submitted instructions and prompts, visible declarations, model decisions, actor corrections, attempt counts, execution evidence and review/commit dispositions. Keep timing and reported token estimates distinct from exact token usage. Compare interpretation success separately from protocol validity, actor correctness, human approval and final execution. A successful commit is not evidence that the earlier model selected the right semantic target. Never replay a captured mutation as part of diagnosis. See [Communication and auditing](CommunicationAudit.md).
