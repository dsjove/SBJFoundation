# Structural representation

The canonical structural language is independent of its wire representation. `SBJStructuralEncoder` selects an internal `SBJStructuralEncoding` strategy using an explicit `SBJEncodingContext`. The strategy renders an intermediate typed evidence tree rather than reading an application document, inspecting an unprojected catalog or interpreting a user's words. The Information Source has no dependency on the encoder or on inference.

## Inputs and disclosure

- Initial schema: a concrete `SBJProjectedSchema`, produced from the metatype-only Information Source. Its selected facets and nomenclature are the disclosure boundary. No instance is constructed or accessed.
- On-demand discovery: `SBJSchemaResponse` records are projected using the same `SBJStaticSchemaProjection` component before encoding. The context chooses concrete nomenclature disclosure; automatic selection must first be resolved by a resource policy.
- Runtime evidence: explicit read, member enumeration, selection and revalidation responses, calculation and preview results, and typed structural failures. No value is retrieved by encoding. Document mutation proposals and execution receipts are encoded as typed evidence.
- Standalone DSL values may be encoded for tests and transport composition.

The encoder never invents an address or selector, resolves a stale reference, executes a method, or fills an omitted field. The raw catalog record is not a wire format.

## YAML

The implemented strategies are YAML 1.2 without anchors (default) and with optional anchors. The representation uses compact flow mappings with top-level array records on separate lines. Mapping fields have stable ordering; string scalars and keys are quoted, including literal `*`, numeric-looking strings, control characters and newlines. Explicit `kind` tags distinguish variants, exact integer and decimal values, dictionary entries with typed keys, enumeration payloads, measurements, dates, URLs and data. Integer lexemes are not converted through floating point; decimals are emitted as exact decimal strings. Non-finite floating-point values are represented by their string spelling rather than an invalid numeric token. Dates use seconds since 1970 and binary data uses Base64. An absent optional payload is distinct from the tagged DSL null value.

Initial schemas declare a catalog namespace once and use numeric declaration ordinals within that scope. An address from another namespace retains its full identifier. On-demand navigation pages declare the namespace once and use scoped ordinals. Detailed inspection retains explicit identities. Canonical ordered steps retain their property names, member, optional, dictionary-key/value and enum payload distinctions. Runtime identity paths and document revisions remain explicit. A page records the offset, optional total and complete/next/truncated continuation. The encoder does not confuse missing evidence with an empty result.

The anchored strategy shares identical nontrivial subtrees by emitted representation, not by Swift type, inferred meaning, case-insensitive title or field similarity. Aliases always follow their anchor definitions. No anchor notation is introduced by the default strategy. Changing the strategy does not change the underlying DSL, actor behavior or projection policy.

Constraint and hint metadata are currently explanatory representations of the declared SBJStructure rules; they are not executable validation rules or reversible Swift serialization. Symbols identify declared resources without exporting bundle filesystem locations. Method overload identities and parameter labels remain explicit; source default expressions are text, never evaluated. The actor remains the authority for validation.

## Resource limits and guidance

`SBJEncodedEvidence` reports UTF-8 byte size and character count; neither is an LLM token count. The encoder rejects a result beyond its explicit UTF-8 delivery limit with `resourceLimit` and does not return a silently truncated payload. This delivery limit is distinct from structural traversal and evidence-generation limits and does not bound all intermediate allocation. Automatic disclosure and model-token budgeting require provider measurements and remain outside the encoder. The existing JSON Schema and expanded-path configuration cases are reserved for additional representation strategies; the encoder rejects them explicitly rather than treating them as YAML or ordinary JSON.

Each strategy supplies model-independent representation instructions. The instruction composer accepts their explicit contribution only with connected structural capabilities. General conversation supplies no structural encoding guidance. The bridge supplies encoding guidance for connected structural sessions; native tools and request decoding remain separate responsibilities.

## Development inspection

The Information Source playground uses `SBJStructureSampleModel` and can toggle YAML representation for the same concrete schema and nomenclature selection. Toggle anchors to compare the emitted text, UTF-8 bytes and character count. Returning to the ordinary inspector retains its explicit runtime request controls. No LLM or live document is involved in initial schema encoding. The regression suites use the same shared sample for static and runtime structural behavior; standalone value representation tests do not require a sample model.

The reference configuration for the Apple on-device model is system inference, enabled, autonomous communication, automatic initial schema, essential nomenclature, YAML without anchors, empty application guidance and concise verbosity. These are provisional policy choices; model accuracy, actual token consumption and automatic policy selection require integrated measurements. Explicit caller choices remain supported.
