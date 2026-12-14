# Communication foundation

The implementation connects text conversation and deterministic structural requests through the Communication Bridge, including candidate-bound mutation and external command execution.

- `SBJConnectedCapabilities` intersects implemented communication support with host access. A general conversational assistant does not inspect host data. Capability presence is not per-operation authorization.
- `SBJSessionIdentity` compares configuration, capabilities, catalog namespace and initial context identity within a model lifecycle. Replacement sessions receive explicit completed historical turns. No failed or cancelled turn is replayed.
- `SBJAIProviderSessionConfiguration` distinguishes session registration from exchange-local tools. Existing provider factories remain compatible for empty registration. Structural providers opt in to the tool contract; the Apple adapter supports autonomous native tools and guided decisions.
- Auditing distinguishes neutral requests and responses from adapter-reported payloads and resource observations. Binary schema and argument bytes are retained in base64 for diagnostics. It is not a hidden reasoning trace. The bridge records canonical requests, responses, rejections and delivered encoded evidence.
- Initial and on-demand disclosure share projected declaration construction. Raw actor records are authoritative internal metadata, not model-facing representations.
- Runtime evidence has cumulative node and byte bounds; these do not measure encoded size or context tokens. Traversal and pagination are separate. Larger requests can fail explicitly and be narrowed.

## Remaining boundaries

The canonical DSL preserves distinct declaration and instance addresses, typed selectors, literal keys, revision-bound references, typed values, paging, failures and operation intents. Full prototype regression migration, historical continuity across revisions, static operation metadata that currently requires instances, arbitrary non-default-constructible structured operands and associated-value enum construction remain unsupported. Native tool schemas, structural encoding, token-budget selection and opt-in evaluation infrastructure are implemented; native model effectiveness requires empirical verification. No claim of complete prototype parity is made.
