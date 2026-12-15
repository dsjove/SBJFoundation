# SBJFoundation agent instructions

These repository-wide instructions apply to all packages. Read the nearest package-level `AGENTS.md` for additional technical constraints. Package instructions supplement these rules; they do not silently override them.

## Explicit dependencies

- Prefer explicit initializers and bindings for application-defined SwiftUI values, configuration, services, state and dependencies. Do not use custom environment keys, environment objects, `@Entry`, or environment injection when explicit initialization is practical. Avoid reliance on ancestor configuration and propagation across adaptive presentations or platforms. Framework-owned environment information and actions (e.g. dismiss, accessibility and color scheme) are appropriate. Explain any necessary exception.
- Avoid default parameter values on internal designated initializers and substantial internal methods when they obscure required dependencies. Pass context explicitly. Public convenience APIs may provide intentional, documented defaults.

## Access control and immutability

- Default stored members to `private let`, computed members and methods to `private`. Prefer immutable values and the narrowest access that satisfies an actual requirement.
- Widen access (`fileprivate`, internal, `package`, `public`, or `open` as appropriate) only when a real caller or supported API requires it. Make a stored property `var` only when its state genuinely changes. Access and mutability are independent decisions: a needed public read does not require a public setter; prefer `public let` or `public private(set) var` when appropriate.
- Avoid widening members or methods merely for convenience, speculative reuse, or tests that can exercise the supported contract. Preserve required protocol witnesses and necessary synthesized/conforming initializers; do not indiscriminately restrict them. Document technically necessary exceptions.

## Reusable extensions and cohesive ownership

- Prefer reusable extensions on the appropriate existing type over disconnected static helper methods. Put an operation with the type or abstraction that owns its semantics; check for an existing extension or shared utility before creating another.
- An enum containing only static methods and no cases is a code smell, not a default utility namespace. Prefer a cohesive extension when the operation naturally belongs to a type. A genuine namespace or independent algorithm/service may justify another design; do not force unrelated functions onto arbitrary types merely to avoid static methods.
- Keep extension scope and visibility appropriate. Avoid polluting standard-library types with package-specific semantics, unnecessary public APIs or circular package dependencies. A reusable cross-package extension belongs in the appropriate shared package, not in duplicated helpers. Keep local implementation details private when they do not constitute reusable behavior.
- Introduce protocols only to solve concrete technical problems, not merely to label responsibilities. Preserve established abstractions and behavior; avoid unrelated refactoring.

## Public API evolution and persisted file compatibility

- SBJFoundation and its consuming applications are maintained by the same small development team. Prefer the clearest correct API and implementation; do not preserve obsolete public API structure or behavior merely for source compatibility. Identify affected consuming call sites and update them when available.
- Persisted file compatibility is a separate concern. Before changing any serialized document, archive, configuration, or other stored file format, identify existing files that could become unreadable or change meaning, explain the impact (including reading old files and writing files older applications cannot read), and obtain a case-by-case decision about compatibility or migration. Do not silently break file compatibility. A source-level API change alone does not require preserving the former API.

## Documentation and agent working materials

- Consumer documentation describes supported library APIs, architecture, behavior, usage and limitations. Do not duplicate executable instructional text, user-facing strings or other canonical literals from source in documentation; describe the contract and reference the owning declaration. API usage examples may demonstrate the public interface without copying implementation text. Do not add or modify consumer documentation to describe refactoring phases, agent progress, migration inventories or implementation work logs.
- If useful for agent work, keep temporary plans, audits, refactoring records and inventories in a git-ignored `/Documentation/temp/` directory at the relevant repository or package root. Do not make the library, tests or consumer documentation depend on those files. Preserve useful historical information locally rather than publishing it as consumer documentation.
- Keep repository-wide agent instructions at the repository root. Package-specific `AGENTS.md` files contain only constraints and guidance specific to that package; refer to the parent instructions rather than duplicating them.

## Testing philosophy

- Organize test source files in directories that reasonably mirror the production Sources directory structure. Group cross-cutting integration tests and shared test support separately when a one-to-one mapping would be artificial.

- Test meaningful production computations, interactions, structural contracts, validation, state transitions and error handling. Coverage alone is not the objective.
- Do not test literal contents of localizable strings. Test localization mechanics within SBJLocalization where those mechanics are the production behavior under test.
- Do not test trivial assignments, synthesized behavior or simple property access unless part of a meaningful behavioral contract.
- For tests and playgrounds exercising SBJStructure-derived functionality, use the canonical sample model and supporting sample types supplied by SBJStructure directly. If a necessary structural edge case is missing, extend the shared sample coverage in SBJStructure rather than creating a competing package-local domain.
- Prefer actual production implementations and representative domain models. Avoid mocks unless necessary for an external dependency, nondeterminism, destructive effects or otherwise inaccessible conditions. Keep necessary substitutes minimal.
- Do not introduce protocols, widen access or change production architecture solely to accommodate tests when an existing contract can exercise the behavior.
- Preserve meaningful regression assertions during restructuring. Tests may be reorganized or consolidated without losing behavioral coverage.
- Distinguish deterministic regression tests from evaluations of probabilistic systems. Model evaluation does not replace deterministic validation.
- A minimal package smoke test may verify compilation and test discovery before production behavior exists; it is not substantive regression coverage.

## Verification

Preserve legitimate regression assertions and document actual verification limits. Do not weaken tests or architectural rules merely to make a change pass. Report changes in public contracts and any unresolved build or runtime issues. Do not claim build/test success without running the relevant checks.

## Umbrella documentation and testing

- Keep `Documentation/PackageDependencies.md` synchronized with the actual local package manifests. Maintain the distinct conceptual hierarchy in `Documentation/SemanticHierarchy.md`; do not depict proposed integrations as existing dependencies. Update the umbrella package manifest, shared test plan and testing workspace when package membership changes.

## Structural transaction ownership

Keep consumer-independent document identity, revision, isolation, validation, candidate authorization enforcement and verified commit coordination in SBJStructure. Application policy and persistence remain host-owned. Semantic address continuity belongs to SBJStructuredSemantics; consumer approval interaction belongs to the consumer. Do not require live-document transactions for ordinary detached transformations or direct local editing. Keep the shared recipe transaction regression tests in SBJStructure and consumer integration tests with their owners.
