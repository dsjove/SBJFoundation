# Fixed native tool protocol

The current decision removes protocol format and guided/autonomous switches.
Use the current Apple Foundation Models API (iOS/macOS 27 and related SDKs).
The two data boundaries are:

- **Instructional DataDefinition:** compact YAML, retaining the existing
  vocabulary inclusion parameters. It describes terminology, never runtime
  values, permissions or execution results.
- **Operational tools:** native Foundation Models Tool, GenerationSchema and
  GeneratedContent. A generated native argument is validated and mapped to
  SBJPathRequest; the deterministic actor returns SBJPathResponse. The adapter
  converts that evidence directly into GeneratedContent. No text parse,
  simulated tool call, synthetic continuation prompt or alternate wire format.

Exact path components have one property, key or ordinal. A resolved result
uses the very same component shapes. Grouped candidates are not concrete paths.
Typed operands share a kind/value grammar with read results, including
structured arrays, named fields, dictionaries and enumeration payloads.
Int64, UInt64 and Decimal use exact literal strings inside their typed carrier
because GeneratedContent represents numbers as Double. Measurements use an exact decimal amount and unit in both directions; actor conversion and validation determine whether a destination accepts them. Nonfinite numbers are not valid mutation operands.

Describe returns immediate literal keys in native component shape. It does not invent ordinal children. Direct write dispatches the direct typed write request and returns its path and receipt, while transform returns the atomic batch receipt. Prefer narrow exact reads; whole-collection reads remain bounded by the existing actor limits.

The tool schema constrains representation, not intent or permission. Actor
validation, current state and host authority remain mandatory. Canonical evidence flow text is used only for audit and byte budgets, independent of provider. It is not the native transcript or its actual occupancy. Native argument JSON remains diagnostic and participates in admission bounds. Native registration cost and transcript behavior
must be measured independently using Apple's APIs.

The finite composite schema (depth 12, 512 value nodes per operand) must be
tested for schema validation, registration cost and inference accuracy on the
actual SDK/model. Malformed generated arguments fail before actor dispatch.
Concurrent callback admission is now supported by a bounded, cancellation-aware deterministic execution gate. The native session uses a DynamicProfile and SessionProperty for dispatch context. Repeated discovery, tool naming and the discovery-to-answer transition remain separate logical review items.
