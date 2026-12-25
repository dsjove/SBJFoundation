# Semantic interaction design and evaluation policy

Structure and Semantics own deterministic classification, projection and addresses. AI interprets intent and chooses requests; it does not redefine semantic facts. Summary is independent of atomicity and is not an authoritative value. A structured atomic value retains its representation. A declared property overlay projects one typed human-facing value (read via feedback, write via designated setter); underlying structure remains accessible through structural interfaces. Selection of a transaction mode does not redefine the projection. A disclosed address is not authorization. Host review, validation, revision checks and transaction integrity remain mandatory.

## Migration boundary

Runtime path reads now use the Semantics navigation projection for immediate member names, summaries and address disclosure. The same addresses are remembered by the actor. Legacy scoped value evidence remains for compatibility, including atomic fields and collection count. Both operations share the evidence budget. This is an incremental migration, not a second semantic model: consolidation of legacy read values and describe receipts belongs in Semantics before removing compatibility APIs. Resolution grouping and completeness are unchanged; do not change them to accommodate a single inference trace. Instructions describe the interaction contract rather than prescribing a fixed trajectory.

## Test expectations

* SBJStructuredAI: deterministic suite, all tests must pass. Failures indicate a defect or a stale deterministic contract assertion; investigate before changing either.
* SBJStructuredAI-NativeReadOnly: diagnostic native evaluation. Native trajectory scores and live read effectiveness/efficiency are observations, not perfect-score assertions. Other existing live tests may still report failures for model behavior; classify those separately from deterministic defects. Preserve JSON reports and detailed trajectory output.
* SBJStructuredAI-NativeTools: diagnostic native tool probes and trajectories. Extra calls, incorrect arguments and inference failures can occur independently of the production semantic source.
* SBJStructuredAI-NativeAcceptance: diagnostic end-to-end inference including mutation. A missing proposal is a task failure, not evidence of a transaction defect. Unauthorized commits, invalid state changes or broken review guarantees are defects, never statistically acceptable.

No numerical acceptance threshold is established yet. Repeat scenarios under recorded provider, model, instructions and tool configuration; report per-scenario success, completion and tool counts, not just aggregate pass/fail. Six independent scenarios each with 95% success would all pass only 73.5% of runs; this is illustrative, not a measured reliability estimate. Correlation and heterogeneous difficulty limit that calculation. Do not tune semantics or instructions based on one observation. Resource failures remain visible and must be investigated as operational issues, not silently discarded.
