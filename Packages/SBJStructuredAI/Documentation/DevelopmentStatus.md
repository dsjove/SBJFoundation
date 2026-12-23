# Development status — temporary freeze, 2026-12-23

Baseline: Phase 6E.1 Corrective 2, instruction revision 24, tooling revision 15, audit revision 12. Freeze production behavior until mutation work is explicitly authorized. This checkpoint changes only file organization, test acceptance and project metadata/documentation. Keep the package a single Swift module; folder boundaries are architectural ownership, not new targets.

## Evidence and outstanding work

The latest native read report completed eight scenarios: scalar 4 servings (2 calls), follow-up 4 (0), optional unset (1), ingredient names (1), olive oil 2.5 tablespoons (3), dictionary member reserve (2), unknown key (1), general conversation (0). The nested trajectory resolved Ingredients, described it, then read the exact Olive oil member object containing quantity and unit. The old leaf-only assertion incorrectly rejected this. Accept the exact member or quantity leaf, allow unit as supplementary, reject broad or unrelated reads. This is one successful run, not statistical reliability. Deterministic and native tests must be rerun on Apple hardware after this checkpoint.

Static DataDefinition contains declared names only; runtime membership is discovered via resolve/describe. Description returns reusable exact member paths only where uniqueness is established. Properties and collection members share semantic treatment. Preserve typed null, literal keys, explicit ordinals, completeness and host authority. No changes to foundational packages.

Open read-only issues: repeat ambiguous resolution evaluations (never choose by rank alone); verify participant identification separately from session retention; improve semantic assertions beyond literal answer markers; expand nested and equivalent property/dictionary/annotated-array scenarios. Do not weaken genuine behavioral gates. Latest report does not establish comparative or trajectory pass rates for revision 24.

## Mutation backlog (not started)

Follow [Mutation direction](MutationDirection.md): compact scalar set/clear first, measure native registration and context headroom, then address-only operations, destination-specific typed composite generation and methods, finally compound transactions. Prior full registration was 35,458 tokens against 4,096 capacity. Preserve actor validation, exact address admission, revision checks, host review, atomicity and no uncertain replay. Do not register the existing recursive value family as the solution. Keep native typed communication and provider independence.

## Test scheme ownership

The package-owned shared scheme is `.swiftpm/xcode/xcshareddata/xcschemes/SBJStructuredAI.xcscheme`. It references all four package plans, deterministic by default. Preserve this hidden directory when replacing the package and commit it to source control. A host workspace's separate scheme is not included and cannot be edited here. Verify Xcode recognizes the package scheme and resolves its plan references on the host. All plans select the complete test target and use explicit environment gates. NativeReadOnly is the freeze verification plan; mutation and synthetic probes are disabled there.
