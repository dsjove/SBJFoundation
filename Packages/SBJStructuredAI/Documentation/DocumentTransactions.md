# Document transactions

Path mutations are not part of the default resolution scope. Full scope is a ceiling; a live snapshot, current exact address and connected authority are required. The host selects transaction mode, not the model. The public default remains structural; prospective automatic assignment is an explicit opt-in. Neither mode treats resolution as permission or successful execution.

## Detached structural transactions

The structural host supplies an isolated, revision-checked commit contract and authorization policy (prohibited, review, or automatic). Review is the public default. The model cannot approve a proposed mutation.

The runtime actor delegates staging, invariant validation, proposal and verified commit to SBJStructure through the semantic path adapter. The host commit must atomically compare document identity/revision, replace content and advance revision, or reject without changing content. Its reader must expose the accepted state immediately. An unverified readback is not a successful acknowledgment.

The default view presents pending review; the consumer supplies the approval decision for the actual proposal ID. Review and commit receipts are audited independently of model output. Do not replay a potentially executed operation.

Composite typed operands construct only supported declared values within explicit bounds and validation. Compound operations stage in an isolated candidate; if a later operation fails, preceding changes are not committed. Exact paths are evaluated against the candidate state at that step. Internal identity-bound actor operations additionally enforce reference continuity. Reference-containing models must supply genuine deep detachment.

## Prospective live property transactions

A host choosing `SBJAIHost.TransactionMode.prospectiveAutomatic` exposes live, single-property assignment without detached candidate construction or a persistence callback. The AI actor delegates through `SBJSemanticProspectiveTransaction` to Structure; it must not duplicate value constraints or the owner-dependent prospective invariant. For an atomic property overlay the declared projected type and write access are used, not its storage wrapper or feedback setter. The owner must support prospective checking, a compatible typed writable location and revision coverage; validation must complete before the setter is invoked. See [Semantic transactions](../../SBJStructuredSemantics/Documentation/SemanticTransactions.md) and the Structure transaction guide.

Currently the explicit mode opt-in is the authority for automatic assignment: the host's structural authorization closure and document editing flag are not consulted for this route; the actor supplies automatic authorization. Full scope and an available live source are still required. Verify this denial-policy boundary before broadening prospective capabilities; it must not be silently confused with structural candidate authorization. The live wrapper supports a finite registered set of operand types, including one optional layer for each built-in scalar; current AI integration registers no additional domain types. An unsupported destination must fail rather than bypass precheck.

`applied` means the live setter returned, not confirmed physical effect, persisted state, or feedback matching the requested value. Readback is a separate observation of actual state; overlay feedback may be unavailable or delayed. Successful live application invalidates prior address evidence. No compound transformation, detached full-document invariant, rollback of external effects or host-review workflow is implied in this automatic mode. Pending structural review and indeterminate commands remain independent effect boundaries.

See [Communication language](CommunicationLanguage.md) for model-facing address semantics and [Mutation direction](MutationDirection.md) for native exposure and remaining measurement gates. Neither transaction implementation requires the rejected recursive tool schema.

## External command infrastructure

External effects are distinct from document transactions. The runtime actor and host command contracts support planning, review, dispatch and acknowledgment. When a command handler and permitted declared external methods are connected, full scope exposes invoke; exact receiver description supplies the literal overload signature and ordered parameters. The actor binds the disclosed signature to the current revision and rejects missing, ambiguous, stale or unauthorized selectors before preparing a command. A command is not a prospective property assignment. Controlled contract tests do not establish end-to-end native acceptance.

A host handler explicitly authorizes the declared external command, resolves its destination and validates its typed arguments. Planning and authorization must be side-effect-free. Review approval consumes the candidate; dispatch rechecks revision, receiver and destination. Use the request identifier as a durable idempotency key at the transport boundary.

Dispatch is not proof of execution. An indeterminate acknowledgment blocks further dispatch until definitively reconciled. Cancellation and context failure cannot roll back an external effect; never retry solely to recover a missing acknowledgment. The host owns durable idempotency across application restarts.
