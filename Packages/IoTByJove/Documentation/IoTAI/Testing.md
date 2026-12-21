# Assistant verification

The model-independent tests use actual facility snapshots to exercise exact target references, explicit permissions, malformed arguments, rediscovery, stale revisions, replay rejection and detached commands that cannot dispatch. These tests are deterministic, not model evaluations.

On a supported Apple Intelligence destination:

- Request discovery status and facility descriptions, including unselected and disconnected entries. Compare the report to current application state; RFID history is not connectivity.
- Request pause/resume, connect and disconnect separately. Reject once, verify no action, then approve with the correct target. Present similarly named facilities and require an unambiguous reference. Verify host ownership and normal stop-before-disconnect.
- Request All Off explicitly for the entire system. Reject a review, change a setting during review and verify the stale operation is rejected. Approve a fresh request and confirm the same targets as manual All Off; a single-device request must not expand to all equipment.
- Repeat with removal, rediscovery, reset, backgrounding, permission changes and unavailable inference. Check status delivery and no duplicate dispatch. Never infer physical results from a completed command.

See [review and routing](AI.md) for the contract. Actual inference requires the supported model and is not a substitute for regression tests.
