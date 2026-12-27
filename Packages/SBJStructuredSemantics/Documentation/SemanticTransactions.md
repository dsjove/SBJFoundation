# Semantic transactions

Two transaction routes reuse Structure: detached structural staging for full-document validation and candidate-bound commit, and prospective single-property assignment for live reference owners. Choose the route explicitly; semantic addresses and typed value conversion are shared. Neither route interprets natural language or defines native tool schemas.

## Detached structural assignment

A human-oriented address is not a programmatic mutation location. For example, a recipe owns ingredients, and a named ingredient owns a quantity. The exact path through those names selects a quantity in a particular document revision. A caller should not need to construct the corresponding structural field and collection indices.

`SBJStructuralTransaction.stageWrite` is a semantic extension of the existing SBJStructure coordinator. It supplies a single exact-path assignment as the coordinator's detached transformation. It introduces no additional host, authorization, pending review or commit types.

```mermaid
flowchart TD
    A[Exact path, typed value, selected revision] --> B[Structural coordinator checks authority and revision]
    B --> C[Isolate candidate]
    C --> D[Semantic navigation of candidate]
    D --> E[Check writable location and bounded typed operand]
    E --> F[Structural replacement]
    F --> G[Structural validation and differences]
    G --> H{Application policy}
    H -->|Prohibited| I[Reject]
    H -->|Review| J[Candidate-bound proposal]
    H -->|Automatic| K[Verified commit]
    J -->|Approve| K
    J -->|Reject| I
```

## Use

Construct `SBJStructuralTransaction<Root>` with the host and traversal options as described in [Structural transactions](../../SBJStructure/Documentation/StructuralTransactions.md). Supply a catalog for the same root type, the canonical literal path and the revision of the snapshot from which that path was selected. The path must be unique, complete and writable. The caller supplies navigation and typed-value bounds and may supply an effect-free operation authorization predicate; this supplements rather than replaces the host's authorization policy.

```swift
let result = try await transaction.stageWrite(
    path: selectedPath,
    value: .decimal(2),
    expected: selectedRevision,
    catalog: catalog,
    limit: 10_000,
    valueBudget: .init(nodes: 100, bytes: 4_096),
    authorizeOperation: { permissions.mayChangeQuantity }
)
```

Here `selectedPath` identifies the ingredient's quantity, and `selectedRevision` is the version of the document used to select it. The path is not a durable identity. A different revision requires the caller to select the target again; the adapter does not automatically refresh or redirect the request. The host must advance its revision for relevant state changes and provide genuine isolation.

The return value is `SBJStructuralTransactionResult`: either `.awaitingReview` with a structural proposal or `.receipt` with the authoritative outcome. Use the same coordinator's synchronous `pendingProposal()` and asynchronous `resolve(_:decision:)` for review. All staging entry points are asynchronous and preserve the caller's isolation domain. Automatic commits and approved proposals await the host commit before returning a receipt. A pending proposal is not a committed mutation. The coordinator's indeterminate-commit protection remains in effect for subsequent semantic and typed operations. Do not retry an indeterminate commit; reconcile with the host.

## Boundaries and failures

The adapter rejects a mismatched catalog root, missing or ambiguous keys, incomplete navigation, virtual enumeration-case targets and nonwritable occurrences. The shared [destination-directed operand conversion](Values.md#destination-directed-operands) determines whether the supplied value is representable using the declared type, not the current value. Semantic navigation and operand failures use `SBJPathFailure`; structural mutation, validation and transaction failures propagate unchanged. A host commit failure propagates as `SBJStructuralCommitFailure`, retaining the underlying error; the structural coordinator owns indeterminate-outcome protection. The adapter does not perform persistence or implement its own validation, review or authorization state machine.

Assignment remains distinct from possession insertion or movement. Existing full typed composite replacement is not equivalent to those operations. All single-operation staging APIs now delegate to the same semantic transformation implementation.

Direct detached operations do not require a document host. As with the underlying coordinator, callers confine the coordinator and host callbacks to one isolation domain.

## Ownership transformation boundary

The existing coordinator now supports the following semantic extensions, each staging one operation:

| API | Supported semantics |
| --- | --- |
| `stageWrite` | Existing typed exact-path assignment |
| `stageRemove(collection:member:...)` | Remove a selected array, set or dictionary member |
| `stageRemove(path:...)` | Clear an optional or every member of a collection |
| `stageInsert(collection:ordinal:value:...)` | Insert a typed array element at a one-based position; nil requests the declared element factory |
| `stageMove(collection:member:destination:...)` | Reorder an array member to `.ordinal(n)`, `.up`, `.down`, `.first` or `.last` |

`SBJSemanticMemberReference` distinguishes `.key(String)` from `.ordinal(Int)`. `SBJPathNavigation.locateMember` selects an immediate member of an exact collection path. Ordinals are supported only for arrays; named references must be unique. No string parsing interprets a numeric title as an ordinal. Selection occurs against the detached candidate, not a cached location. Insertion accepts positions 1 through count + 1; move accepts final positions 1 through count. A move to the existing position (including first/up and last/down) propagates the coordinator's existing `noObservableChanges` outcome without a commit. Invalid positions propagate the structural collection engine's `invalidIndex` error.

```swift
let result = try await transaction.stageMove(
    collection: selectedCollectionPath,
    member: .ordinal(3),
    destination: .first,
    expected: selectedRevision,
    catalog: catalog,
    limit: 10_000
)
```

Operations use typed structural collection mutation, not reconstruction of the existing members. They retain authorization, candidate validation, review and commit behavior. `SBJPathNavigation.Node.supportedOwnershipOperations` exposes structurally supported ownership operations for a writable snapshot occurrence. Presentation policy remains caller-owned; structural support does not constitute authorization or ensure a specific candidate satisfies cardinality and other invariants. Optional-wrapped collection operations are not added here. Append is explicit insertion at `.last`; Write continues to mean assignment.

## Ordered compound transformations

`stageTransformations` accepts a nonempty array of `SBJSemanticTransformation` values. It applies them in order to one detached candidate using the existing structural coordinator, which validates and reviews the final candidate and commits once. Each operation selects its exact address against the state resulting from previous operations. This is an explicit sequential-state contract, not a guarantee that an ordinal or name selected in the original revision retains its identity after a prior reorder or rename. Callers requiring original-member continuity must express the appropriate subsequent address; automatic identity rebinding is not provided. No operation is independently committed. Any failure discards the candidate. A shared operand budget bounds the sequence; the navigation limit applies to each traversal and the number of operations (the existing single-operation zero-limit diagnostic is retained). Authorization remains candidate-bound through the structural coordinator.

`stageInsert(collection:destination:value:...)` accepts `.ordinal(n)`, `.first`, or `.last`. `.last` appends against current staged cardinality, including after an earlier insertion/removal, without exposing the count to callers. Existing ordinal overloads remain available. Nil requests the declared factory. `stageWrite` does not implicitly append.

Transfer, Copy and Search remain deferred (see Ownership). Declared methods use their independent effect and invocation contracts; native AI method exposure is a consumer concern.

## Prospective single-property assignment

`SBJSemanticProspectiveTransaction` adapts the existing `SBJProspectiveTransaction` for exact semantic paths against a live reference model. It checks revision and exact navigation, selects the declared projected operand type, performs bounded typed conversion and delegates owner/operand validation and authorization to Structure. An ordinary property requires a reference-writable location on a prospective-checkable owner. An overlay instead selects the declared overlay owner and designated write location. No setter may run before the prospective precheck and authorization pass. The same isolation domain must serialize snapshot access, revision observation, review and assignment. Revision coverage must include replacement of an owner and relevant business state.

The underlying wrapper's default authorizer requests review; an explicitly selected automatic policy applies a passing operand immediately. Pending review retains the exact proposal ID and revision-bound operation in the wrapper; resolve it through the same wrapper. An applied receipt means the setter returned, not that an external effect was acknowledged. The caller owns any separate observation of actual feedback. Rejected, incompatible, stale or unsupported operations must not reach the setter.

The dynamic entry point currently dispatches through a registry keyed by the declared projected value metatype; it starts with supported scalar types and permits registration of additional Sendable operand types. A typed overload accepts the explicit Sendable metatype. This registry is a compatibility boundary for prospective transaction dispatch, not a construction registry. Swift cannot establish its marker protocol `Sendable` by casting an erased metatype, and the Structure coordinator requires stable Sendable operands. A successful `Decodable` or `LosslessStringConvertible` construction does not establish that guarantee. Eliminating the dispatch registry requires a typed prospective capability retained by Structure's property metadata, rather than another inventory of concrete types or an unchecked Sendable cast. Neither entry point may derive a type from runtime feedback. Construction, typed assignment capability and owner precheck remain separate gates. Optional clear and custom compound types are supported only where these contracts are satisfied.

This path does not stage a detached candidate, run a full-document post-mutation invariant, perform collection transformations or promise compound atomicity. It does not implement an independent document transaction engine. Use Structure's [Structural transactions](../../SBJStructure/Documentation/StructuralTransactions.md) for precheck and structural guarantees; see [Semantic projection](SemanticProjection.md) for type/read semantics.

Built-in prospective operand registrations include the corresponding singly optional scalar types, so an explicit semantic null can clear a compatible optional property without bypassing Structure precheck. Nonregistered overlay or compound types still require a declared consumer registration.
