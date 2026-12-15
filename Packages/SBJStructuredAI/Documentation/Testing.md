# Testing

Use the shared Debug scheme and `SBJStructuredAI.xctestplan` or `swift test`. Structural tests and playgrounds use the shared SBJStructure sample. Ordinary regression tests require no live inference. The integrated bridge tests use scripted provider responses to exercise actual tool decoding, actor dispatch, projection, encoding, authorization, session replacement and auditing.

Live tests are opt-in (set flags to `1` in the test plan or environment). Apple silicon and a supported ready model are required. Reports contain actual answers, evidence markers, errors, timings, tool-call counts and audits; markers are limited checks, not comprehensive semantic accuracy scores.

| Flag | Implemented evaluation |
| --- | --- |
| SBJ_RUN_LIVE_CONVERSATION_TESTS | Native Apple tool-mode conversation, domain discussion, continuity, verbosity requests and unprompted structural participant selection |
| SBJ_RUN_LIVE_QUERY_TESTS | System-model recipe query |
| SBJ_RUN_LIVE_CONTINUITY_TESTS | Two-turn recipe read and calculation |
| SBJ_RUN_GUIDED_EVALUATION | Guided recipe query |
| SBJ_RUN_LIVE_EVALUATION | Comparative system-model matrix |
| SBJ_RUN_COMPARATIVE_EVALUATION | Same comparative matrix |

The matrix compares autonomous/guided modes, automatic/discovery/outline/catalog disclosure, nomenclature and YAML anchors. `SBJ_MATRIX_REPETITIONS` controls repetitions (1–10). `SBJ_EVALUATION_REPORT`, `SBJ_GUIDED_REPORT`, and `SBJ_MATRIX_REPORT` override the respective absolute report paths. `SBJ_CONVERSATION_REPORT` overrides `/tmp/sbj-structuredai-conversation.json`. The conversational evaluation checks no calls during general discussion, recall of a conversation preference and at least one native tool request for a document-specific question in both fresh and continuing sessions. Review response quality, brevity, genuine clarification and structural results separately; these checks do not establish full structural accuracy. Default paths use `/tmp/sbj-structuredai-*`. Reports may contain private information. Other legacy prototype evaluation flags and filters remain reserved; they do not enable migrated suites.

## Model and session lifecycle

Deterministic tests exercise the actual assistant, model and session lifecycle using a controlled external inference substitute. No test requires an application document or live inference by default. Enable `SBJ_RUN_LIVE_LIFECYCLE=1` for the native system model integration test, and `SBJ_RUN_LIVE_PCC_LIFECYCLE=1` separately for Private Cloud Compute. Both require a supported OS, architecture and ready selected model. An enabled test fails if the model is not ready. No natural-language literal answer is asserted.

## Presentation

Presentation manager tests exercise submission, duplicate submission prevention, transcript export, reset and late-response rejection against the actual assistant lifecycle. The shared controlled provider is in test Support. Verify native view composition, direct audit presentation, sharing, reset confirmation, keyboard editing and availability interactively using the System Assistant playground.

## Static discovery and disclosure

Deterministic tests use the canonical recipe sample and shared supplemental structural edge samples supplied by SBJStructure to exercise catalog identity, exact paths, navigation, optional and enum declarations, atomic boundaries, method metadata, traversal filters, partial path ranking, paging, truncation and concrete projection. The supplemental edge sample traps any evaluation of its sentinel computed property or methods during static discovery. The canonical recipe sample is also used by the Information Source playground and instance-independence regression. Runtime changes must not affect static metadata. No live inference environment switch is required.

The shared samples are compiled under `DEBUG`, so sample-driven tests and playgrounds are debug-only. Use the ordinary Debug test configuration. The system assistant playground intentionally has no Information Source to exercise general conversation independently.

## Runtime selection, reads and calculations

Debug tests exercise the actual runtime actor against the shared `SBJStructureSampleModel`, including collection selection, literal dictionary keys, duplicate titles, optional and enum state, atomic values, paging, host availability, reference invalidation, exact method identities, typed arguments, authorization and detached calculation results. No inference is involved and no live flags are required. The Information Source preview can request runtime evidence on demand. The System Assistant preview remains a general text-only assistant.

Consolidation regressions cover completed-turn restoration, registration/context session compatibility, provider observations and measurement journaling, selective declaration projection, and cumulative runtime evidence bounds. Run the native Debug test plan and all three playgrounds after installing the shared supplemental sample.

## Structural representation

The encoding regression suites exercise exact typed values and literal keys, escaping, deterministic anchor reuse, explicit UTF-8 delivery limits and capability-aware instruction contributions. Shared recipe-sample tests exercise initial and on-demand disclosure, scoped declaration IDs and actual addressed runtime responses. The Information Source playground has a YAML representation toggle and anchor option, with byte and character measurements. These are representation measurements, not model tokens. Native comparison is opt-in using the live flags above.

## Streaming, feedback and resources

Deterministic lifecycle tests exercise full provisional snapshots, late-result rejection, text-only context recovery, unknown-occupancy rollover, explicit history omission, rating retention across manager replacement, opt-in sanitized diagnostic classification/export and deletion. Structural tests exercise paged reference-history recovery and stale/forged reference rejection. Resource-policy tests include overflow-sized provider measurements. Live guided and autonomous evaluations exercise the native generation paths; validate actual streaming, speech and model effectiveness in the native acceptance environment.

Native visual acceptance: on macOS and Mac Catalyst, inspect an empty audit and an audit with multiple events and long payloads. Resize the sheet; scroll over text and whitespace, check system scroll indicator interaction, copy an individual event payload and verify Share exports the complete snapshot. After scrolling over long payloads, dragging the scroll indicator, copying, sharing and resizing, check that Done still dismisses the sheet on the first activation. Reopen and repeat, including after cancelling reset confirmation. Confirm the trailing margin keeps payload text clear of the indicator. Indicator persistence follows system preferences. Verify empty transcript centering before a turn and after reset, with the composer and availability area outside its viewport. Check the audit’s Share, reset confirmation and Done actions, and the feedback sheet’s Done and share actions, with default and overridden nomenclature.

## Ordered-path actor contract

`SBJPathExchangeTests` exercises provider-independent request semantics and actual response projection: literal keys and root paths; nested dependent branches without a Cartesian product; exact membership; invalid weights and malformed alternatives; unmatched occurrences and incomplete enumeration; immediate-only nomenclature; typed null versus runtime state; and review, commit, readback and failure distinctions. `SBJPathEvidenceEncodingTests` exercises the bounded YAML transport. Debug-only `SBJPathActorBoundaryTests` verifies static resolution and description without host access, type-only rejection of runtime operations, and single-snapshot description. `SBJPathNavigationTests` uses the shared recipe and static edge samples for strict primary-title matching, immediate children, literal dictionary keys, duplicate titles, nested ownership, transparent optionals, active/inactive enum cases, atomic boundaries and incomplete enumeration. `SBJPathMatchTests` exercises the production matcher independently of the domain: case-insensitive comparison, coverage and inversion order, repeated occurrences, terminal alignment, depth neutrality, literal input and correspondence bounds. `SBJPathResolutionTests` uses the canonical shared models for grouped alternatives, correlated nested branches, unrecognized runtime keys, ambiguity, disclosure limits, and live navigation that does not evaluate an unrelated sentinel computed leaf. `SBJPathExecutionTests` exercises strict bounded reads, typed assignment, review/rejection/approval, selected-member writes, incompatible values and invariant failures, stale names and revision-bound evidence, changing host authorization, and indeterminate commits without replay. Native path registration is executable; these deterministic tests do not establish live LLM behavior. The legacy actor/provider regression tests continue to exercise the existing contract.

`SBJPathToolTests` checks capability-gated strategy registration, typed paths, member removal, atomic operation decoding and malformed arguments. `SBJNativePathToolTests` exercises actual native schema construction and relay calls without model inference. `SBJPathDispatchTests` checks registered custom-provider path dispatch and host-owned review through the assistant. Native guided decision tests use the resolved-path contract. The retired Search registration measurements are no longer produced.

## Foundational regression ownership

Test semantic navigation, ranking, grouping and projection algorithms in SBJStructuredSemantics, and structural transaction guarantees in SBJStructure. AI tests exercise delegation, communication representation, reference continuity, capability enforcement and review orchestration against the shared recipe. Native provider registration and execution require a supported Apple environment.

## Resolved-path transformation regression coverage

The ordered-path actor and language tests cover compound movement, assignment, insertion and removal under a single review and commit, rollback and failing-path diagnostics, ordinal evidence refresh after revision changes, and lossless distinction between literal names and ordinal path components. Path instruction tests check independent example inclusion and capability gating. These are deterministic tests of the typed contract, not native inference evaluations.

Presentation regression tests exercise previous/next prompt recall, preservation of unfinished and edited drafts, reset behavior, local conversation filtering and audit snapshot filtering. Native focus, sheet layout and scroll interaction require platform UI verification.
