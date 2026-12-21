# Coding standards

These repository-wide rules are normative for all SBJFoundation packages. Package-specific constraints supplement them; they do not silently override them. Read these rules before implementation, refactoring or test changes. See [repository instructions](../AGENTS.md) and [umbrella testing](Testing.md).

## Swift and isolation

Use Swift tools 6.4 and Swift 6 language mode. Each manifest declares one local `foundationSwiftSettings` array and applies it to every target, including macros, playgrounds and tests. Enable `ApproachableConcurrency` and set `.defaultIsolation(nil)`. Keep the deployment minimums at iOS 17, Mac Catalyst 17, macOS 14, watchOS 10, tvOS 17 and visionOS 1.

Declare UI and other main-actor ownership explicitly in packages. Use actors for independently owned mutable state. A nonisolated async function can stay on its caller’s actor. Use `@concurrent` when the work must leave that actor. Apply the same isolation rules to tests as to production code.

SwiftUI sample apps use Swift 6 language mode, Approachable Concurrency and a MainActor default for app code. Keep the packages they import independently configured.

## Formatting

Use literal tabs for Swift indentation, not runs of spaces. Each nesting level adds one tab. Do not use spaces to simulate indentation; spaces remain appropriate between tokens and within text literals.

Method and initializer declarations with three or more parameters must break after the opening parenthesis. Put each parameter on its own line, indented one tab beyond the declaration. Put the closing parenthesis and opening brace on their own line at the declaration's indentation. If the signature has `async`, `throws`, a return type or a generic constraint, retain those parts of the signature after the closing parenthesis as appropriate. This applies to declarations, not automatically to every call site. Follow the same convention in new Swift documentation examples.

```swift
struct CharacterSummary {
	private let name: String
	private let currentHP: Int
	private let maximumHP: Int

	init(
		name: String,
		currentHP: Int,
		maximumHP: Int
	) {
		self.name = name
		self.currentHP = currentHP
		self.maximumHP = maximumHP
	}

	func describe(
		includeName: Bool,
		separator: String,
		includeMaximum: Bool
	) -> String {
		let health = includeMaximum ? "\(currentHP)/\(maximumHP)" : "\(currentHP)"
		return includeName ? name + separator + health : health
	}
}
```

Keep unrelated formatting churn out of behavioral changes. Existing source is not declared compliant merely by adding this standard.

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

## Testing philosophy

- Organize test source files in directories that reasonably mirror the production Sources directory structure. Group cross-cutting integration tests and shared test support separately when a one-to-one mapping would be artificial.

- Test meaningful production computations, interactions, structural contracts, validation, state transitions and error handling. Coverage alone is not the objective.
- When testing internal behavior, supply explicit values for API parameters instead of accepting production defaults, including nested configuration and resource limits. Defaults may evolve independently of the behavior under test. Shared test-only fixtures can pin explicit baseline values and allow scenario-specific overrides; do not derive those baselines from production defaults. Use default arguments only in tests intentionally exercising the default API shape, configuration or integration contract, and make that intent apparent in the test name or assertions.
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
