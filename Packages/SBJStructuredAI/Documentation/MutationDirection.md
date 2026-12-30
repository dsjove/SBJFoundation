# Mutation design and acceptance sequence

Resolve, describe and read are the established foundation. Their semantic contracts, evidence and capability boundaries are not to be redesigned as part of mutation work. This guide owns the intended mutation communication design; [Document transactions](DocumentTransactions.md) owns the execution guarantees, [Apple tool integration](AppleToolIntegration.md) owns the native representation investigation, and [Testing](Testing.md) owns acceptance.

## Requirements

- Annotate the existing domain once. Do not create an AI-specific business model, per-property tools, parallel resolver, transaction coordinator or application-specific adapter to compensate for a framework gap.
- Preserve the provider-neutral typed request/result boundary. Use native typed tool arguments and results. YAML is for static vocabulary only; no generated JSON strings, expression evaluation, flattened serialization of arbitrary trees, or simulated invocation. The canonical bounded composite value model is useful for internal execution and read evidence; it is not a requirement to make every possible operand generatable in every native call.
- Register only connected capabilities, use concise purpose/parameter descriptions, keep a small tool inventory and disclose static and runtime details progressively. Never register a universal recursive operand schema, even a finite depth-unrolled version with named references. Do not retain it as a fallback. The registration budget must leave room for useful exchanges, not merely pass admission.
- Semantic destination metadata determines admissible operation and operand type. A native operand supplies a primitive value, not a model-selected discriminator or destination type. Exact current address, ambiguity, compatibility, constraints, authorization, isolation, revision, review and receipts are independently enforced. No inferred selectors, permission, unit conversion or default construction outside the existing declared contract.
- Keep one semantic mutation language and one execution boundary. A native action need not correspond one-to-one to an internal operation enum. Keep selection autonomous; no mandatory resolve/describe/read sequence if current exact evidence is already sufficient. Do not read a value merely to learn its declared type.

## Semantic contract

A request expresses an operation, one exact current target (with a member/position where required), and the minimum typed operand needed by that operation. The host, not the model, selects transaction mode. Existing `SBJPathRequest`, `SBJSchemaValue`, `SBJSemanticTransformation` and the semantic transaction adapters are the starting point; changing the native representation does not require changing these types or inventing a second domain grammar.

| Operation | Required information | Meaning / execution boundary |
| --- | --- | --- |
| Assign scalar or atomic value | Exact target and compatible typed operand | Replace the declared value; an overlay targets its projected value and designated setter, not feedback or the containing object. |
| Clear optional | Exact optional target and explicit null/clear | Establish absence, not an omitted operand or empty collection. Supported only if the destination and selected transaction can represent it. |
| Remove | Exact collection/member, or explicit clear of optional/collection | Terminate ownership using existing semantic removal; not assignment of an invented value. |
| Insert | Exact collection, supported destination, declared default or typed element | Use the existing factory or construct a supported declared element; never infer a missing field or silently append. |
| Move | Exact collection, unique member and supported final position | Reorder in the same possession; not transfer or copy. |
| Invoke declared external method | Exact receiver, declared method/overload and typed arguments | Use existing method/effect authority; connect/disconnect are commands when declared as such. A genuinely declared writable connection property is instead an ordinary prospective assignment. No special device tool. |
| Compound transform (supported ordered edits) | Explicit ordered operations and operands | One isolated structural candidate, validate/review/commit once. Never emulate this with separate committed writes. |

An atomic value may be a scalar or a compound value. A property overlay is stronger: it projects a single human-facing typed value while preserving structural constituents for structural consumers. Scalar and overlay assignment are the first implementation scope. A declared optional, collection, compound type or method does not automatically establish that its operand can be generated or executed in the selected mode.

Resolve supplies bounded ranked candidates and declaration facts for concrete addresses. Describe supplies meaning and immediate child/member evidence. Destination type, optionality, constraints, supported operations and relevant argument/element declarations come from Semantics/Structure, not from type-name parsing, runtime value sampling or model speculation. Existing resolution results do not disclose a complete operand schema: grouped candidates lack per-alternative declaration metadata, and an element type/construction contract is not fully surfaced. If a later operation requires additional metadata, extend the owning semantic projection narrowly, independently and with deterministic tests; do not expand initial vocabulary or alter the resolver to support it. Omitted metadata is not proof of absence.

The Character consumer retains detached invariant validation and exact host review by default. The live-device consumer explicitly opts into prospective single-property precheck and immediate setter application. This is not a global relaxation of review, nor a promise that all structural assignments, optional clears or method invocations work in the live mode. A successful setter receipt is not feedback or device acknowledgment. See [Document transactions](DocumentTransactions.md).

## Native tool inventory and progression

The implementation retains the three stable tools `resolve`, `describe`, `read`. Native write, transform and invoke share native primitive scalar values, without a kind discriminator or a union of declared Swift types. Exact literal strings preserve numerical precision; explicit native null represents absence. The declaration and its public construction contract determine compatibility. No depth-unrolled references to operands remain. Registration depends on actual connected capabilities:

| Connected full-scope authority | Additional tools |
| --- | --- |
| Structural mutation | write, transform |
| Prospective mutation | write |
| External command | invoke |
| Structural mutation + command | transform, invoke (one-operation transform replaces write) |
| Prospective mutation + command | write, invoke |

This preserves a maximum of five tools without silently dropping native single-property assignment. No tool count alone proves feasibility.

1. **Scalar/overlay set and supported clear:** implemented; use the owning semantic conversion, exact path and selected transaction mode. Optional registered operands support explicit null through the prospective wrapper. Explicitly declared Sendable string scalar destinations use the shared typed prospective path without per-type registration; other unsupported types retain the existing dispatch restriction. A successful construction is not evidence of owner admission.
2. **Ownership operations:** structural transform exposes remove, move, and insertion through a declared default or a scalar operand. An explicit native null is not an omitted operand.
3. **Destination-specific typed composite operands:** deferred. Only after selection reveals the declared target, investigate bounded generation of the particular construction/element type. Do not assume automatic in-call schema replacement. Canonical internal composite values remain supported.
4. **Declared external methods:** describe may disclose a host-permitted external command at an exact receiver. Invoke uses its literal signature and explicit ordered scalar arguments, followed by the existing host command lifecycle. Calculations and local methods remain outside native exposure. The audited IoT host's connection control is a writable Connected property; no command handler is necessary for that property.
5. **Compound operations:** structural transform stages supported ordered edits in one isolated candidate, reviews and commits once; prospective mode does not imply batch atomicity.

This is an implementation candidate, not a native acceptance result. Run the deterministic and native plans in Testing.md, including actual combined token measurements. Unsupported measurement or inference remains an acceptance item, not a reason to loosen semantics. Do not broaden composite construction before a bounded destination-specific native path is demonstrated.
