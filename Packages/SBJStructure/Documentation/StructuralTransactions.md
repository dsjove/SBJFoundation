# Structural document transactions

## Purpose and boundary

A typed change to a Chair's material may come from a direct form binding, a structured operation or an import. The source of the request is irrelevant to transaction integrity. SBJStructure provides optional revision-bound coordination around its existing isolation, mutation, invariant and comparison primitives. The application owns live state, policy, concurrency isolation and atomic persistence. Consumers select typed transformations and present any required approval. Human names and semantic address continuity are outside this contract. External effects must never be staged as document transformations.

Direct local edits and detached staging remain valid without a document host. No model annotation, persistent file format or mandatory document wrapper is introduced.

## Public contracts

| Contract | Responsibility |
| --- | --- |
| `SBJStructuralDocumentRevision` | Document identity and logical revision |
| `SBJStructuralDocument<Root>` | Current content, isolation policy and editing capability |
| `SBJStructuralTransactionHost<Root>` | Synchronous read, optional asynchronous throwing atomic commit and candidate authorization callbacks |
| `SBJStructuralMutationAuthorization` | Prohibited, review or automatic policy |
| `SBJStructuralTransaction<Root>` | One candidate at a time, stage and resolve |
| `SBJStructuralTransactionProposal` | Unique candidate ID, base revision and detached difference evidence |
| `SBJStructuralReviewDecision` | Approve or reject an exact proposal |
| `SBJStructuralTransactionResult` | Awaiting review or final receipt |
| `SBJStructuralTransactionReceipt` | Rejected or verified committed revision |
| `SBJStructuralTransactionError` | Explicit failure including uncertain commit |

The host provides genuine detachment for reference-containing roots. A read-only document can omit editing capability; a host without commit capability cannot stage a transaction. The default authorization policy is review, not automatic. The coordinator and callbacks must be confined to a single caller-owned isolation domain; reentrancy is rejected throughout an asynchronous commit, but this is not a concurrent lock or a Sendable service.

## Execution

```mermaid
flowchart TD
    A[Typed transform and expected revision] --> B[Check capability, policy and current revision]
    B --> C[Detach original and working state]
    C --> D[Apply transform and validate candidate]
    D --> E[Compute detached difference evidence]
    E --> F{Candidate policy}
    F -->|Prohibited| X[Reject]
    F -->|Review| G[Return proposal ID and differences]
    G -->|Reject| X
    G -->|Approve| H[Recheck state, policy and invariants]
    F -->|Automatic| H
    H --> I[Await host atomic persistence and replacement]
    I --> J{Readback verifies accepted state}
    J -->|Yes| K[Committed receipt]
    J -->|No or commit throws| L[Indeterminate; block further transactions]
```

Call `stage(expected:authorizeOperation:transform:)` with a typed, effect-free transform. The expected revision must correspond to the selection that produced the transform. The optional independent operation authorization callback is checked again before committing. Compound operations can use one transform, so an intermediate failure never reaches persistence. The final result is detached and validated; empty or indeterminate difference evidence is rejected. Supported roots are structured models and structured enums. Evidence describes the selected structural projection, not all hidden or excluded state. Use full stored-state comparison for continuity and acceptance checks. A host policy requiring visibility into additional state must enforce that policy independently.

If review is required, `pendingProposal()` supplies fresh detached evidence and `resolve(_:decision:)` consumes the exact proposal ID. A wrong ID does not approve another candidate. Approval does not rerun the transform. Reference values in evidence must be treated as read-only. Rejecting a proposal does not invoke persistence. An automatic operation cannot bypass a newly required review; a changed policy, changed content or stale revision fails before persistence.

The asynchronous throwing commit callback receives the candidate and expected document. It must atomically compare identity, revision and expected state, persist the candidate, publish the accepted content, advance revision and immediately expose the accepted state through read. The host must serialize or reserve the expected document across suspension, including independent edits and persistence operations, and must not return before durable acceptance. It must not partially commit on rejection. The coordinator rechecks authorization and invariants before invoking commit and verifies identity, a changed revision and full stored-state equivalence after it returns. A thrown commit or unverifiable readback cannot establish rollback: the coordinator marks the result indeterminate and blocks subsequent transactions. Reconcile actual state with the application before constructing a new coordinator; never automatically retry. A thrown host error is preserved in `SBJStructuralCommitFailure.underlyingError`; an unverifiable readback throws `commitIndeterminate`. Both quarantine the coordinator. Cancellation before commit does not imply an uncertain outcome; cancellation during commit is handled according to the actual host outcome. The coordinator verifies returned acceptance even if cancellation was requested during persistence. The caller must await `stage` and `resolve` within its isolation domain.

## Example

For a host configured with the shared recipe, a consumer can stage a compound scale operation without knowing any presentation mechanism:

```swift
let result = try await transaction.stage(expected: currentRecipe.version) { recipe in
    var candidate = recipe
    _ = try candidate.scaleRecipe(toServings: 8)
    return candidate
}
switch result {
case .awaitingReview(let proposal):
    // Present proposal.differences; call resolve only with an explicit decision.
    _ = proposal.id
case .receipt(let receipt):
    // Use the authoritative disposition, not the proposed values.
    _ = receipt.disposition
}
```

## Regression coverage

`SBJStructuralTransactionTests` exercises the actual coordinator using the canonical recipe and a minimal asynchronous persistence boundary. Coverage includes automatic compound commit, review evidence and derived values, rejection and proposal identity, capability denial, invalid and no-op changes, stale identity and revision, changed state without revision, policy changes, reentrant callbacks across suspension, document replacement during commit, preservation of host failure provenance, and rejected or unverifiable commits without retry. Run the normal `SBJStructureTests` target in Debug using the supported Swift toolchain. See [Structural isolation](StructuralIsolation.md) for the prerequisite detachment and comparison contracts.
