# Document transactions

Path mutations are not part of the default resolution milestone. Full scope exposes supported path edits only when the live host provides an authorized atomic commit. The model cannot approve a proposed mutation. The host policy selects prohibition, user review or automatic authorization; neither permission nor success can be inferred from resolution.

The runtime actor delegates staging, invariant validation, proposal and verified commit to SBJStructure through the semantic path adapter. The host commit must atomically compare document identity/revision, replace content and advance revision, or reject without changing content. Its reader must expose the accepted state immediately. An unverified readback is not a successful acknowledgment.

The default view presents pending review; the consumer supplies the approval decision for the actual proposal ID. Review and commit receipts are audited independently of model output. Do not replay a potentially executed operation.

Composite typed operands construct only supported declared values within explicit bounds and validation. Compound operations stage in an isolated candidate; if a later operation fails, preceding changes are not committed. Exact paths are evaluated against the candidate state at that step. Internal identity-bound actor operations additionally enforce reference continuity. Reference-containing models must supply genuine deep detachment.

See [Communication language](CommunicationLanguage.md) for model-facing address semantics.

## External command infrastructure

External effects are distinct from document transactions. The runtime actor and host command contracts support planning, review, dispatch and acknowledgment, but the current model-facing resolved-path tools do not expose invocation. These internal contracts are tested independently; they do not establish end-to-end model acceptance.

A host handler explicitly authorizes the declared external command, resolves its destination and validates its typed arguments. Planning and authorization must be side-effect-free. Review approval consumes the candidate; dispatch rechecks revision, receiver and destination. Use the request identifier as a durable idempotency key at the transport boundary.

Dispatch is not proof of execution. An indeterminate acknowledgment blocks further dispatch until definitively reconciled. Cancellation and context failure cannot roll back an external effect; never retry solely to recover a missing acknowledgment. The host owns durable idempotency across application restarts.
