# Structural isolation and resulting changes

## Ownership

SBJStructure supplies typed metadata, local transformations, validation and comparison. The application owns the isolation guarantee, live document revisions, authorization policy, atomic persistence and command dispatch. SBJStructure also supplies optional [revision-bound transaction coordination](StructuralTransactions.md), which enforces the host policy and verifies commit outcomes; it does not replace host ownership. Nothing in the structural metadata proves that copying a Swift value isolates its references, or that a getter, setter or method has no external effects.

## Isolation contract

`SBJStructuralIsolation<Root>` accepts a host-supplied, throwing detachment closure. Each call must preserve the logical document state while creating an independent copy of all mutable references. The host must prevent concurrent changes while creating snapshots and must keep getters, validation, setters and staged methods free of external side effects. Arguments and replacement values must not alias live mutable state. Returned reference values and reviewed snapshots must be treated as read-only or independently detached. `.valueSemantic` is an explicit opt-in for an audited, entirely value-semantic model, not a reflection-based test. The framework rejects a class root returned with the same object identity; it cannot automatically verify nested references. Class conformance to SBJStructure does not itself establish this guarantee. A direct descriptor write on a class receiver changes that instance, whereas a detached transaction must operate on the host-provided independent copy.

```swift
let isolation: SBJStructuralIsolation<Recipe> = .valueSemantic
let result = try SBJStructuralMutation.replacingIsolated(
    recipe, at: resolvedLocation[...], with: requestedValue,
    isolation: isolation, options: .all)
// Review result.differences, then persist result.candidate only after
// verifying the original revision and obtaining any necessary approval.
```

`SBJStructuralMutation.staging` is the common boundary for other local typed transforms, including collection operations. Both paths detach the original and working candidate, perform the transform, detach its result, validate the result and compute actual visible consequences. A thrown operation returns no proposal. A host must not use this boundary to wrap persistence, network I/O or device commands. Direct `replacing` performs a local typed edit; use staging for isolated review.

## Structural differences

`SBJStructuralCompare.equals` (in SBJLocalization) remains the exact stored-state equivalence witness. `SBJStructuralDifferences.between` in SBJStructure compares the selected structural projection instead. It uses generated traversal and typed equality, and provides before/after occurrences with canonical identity, current location, display path, value and writability. A changed read-only or computed value is a consequence, not a separate write request. Atomic roots and associated enum roots are supported. Membership and order changes are reported at the container; unchanged collection shapes are compared through descendants. Ambiguous identities and unsupported opaque leaves are reported as indeterminate rather than compared by display strings. A conservative equality witness may report inequality when it cannot establish equivalence. A comparison-disabled root cannot verify an isolated calculation or a structural document transaction; these operations reject it before invoking the calculation or staging the transaction.

A projection is not a complete audit of private or excluded state. A consumer needing proof of no stored-state changes must also use the full stored-state equivalence contract. Indeterminate differences must not be presented as confirmed changes or silently discarded. The original and candidate must be stable while comparing and reviewing; occurrences are typed values, not deep immutable serializations.

## Method effects

Methods remain discoverable through nomenclature. Models now explicitly classify them using `methodEffect(for:)`, with an overload identifier rather than the Swift `mutating` flag:

- `.unspecified` (default): no staging authorization.
- `.calculation`: local calculation with no receiver mutation or external side effects.
- `.documentMutation`: isolated document change; no external side effects.
- `.externalCommand`: separate host-authorized execution; never preview or stage.

`SBJMethodMetadata.invokingIsolated` rejects external and unclassified methods. For nested catalog-level receiver selection, see [semantic method navigation](../../SBJStructuredSemantics/Documentation/StructuralMethods.md). The underlying typed local invocation entry point rechecks the method effect against the concrete receiver metadata before invoking it. Calculations must establish that the receiver/root has not changed using structural equivalence. Neither classification nor structural comparison replaces authorization or proves absence of external side effects. Direct invocation is a typed execution primitive; callers own authorization and execution policy.

## Recipe sample

The DEBUG sample models a recipe, ingredients, cooking instructions, pantry inventory and recipe-card preferences. `totalMinutes` clamps the requested combined duration to the declared limits. Scaling changes servings and ingredient quantities together; `totalCalories` is derived from servings and nutrition.
