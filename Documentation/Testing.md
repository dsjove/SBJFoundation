# Testing SBJFoundation

Each library owns its regression tests and can be built and tested independently. The umbrella is a dependency aggregator, not a substitute for package-level verification. Tests using structural information use SBJStructure's shared recipe and edge samples; Chair in the semantic hierarchy is an explanatory example, not a new test fixture.

Open `SBJFoundation-Testing.xcworkspace` to work with the local packages. `Packages/Testing.xctestplan` lists the package test targets, including SBJStructuredSemanticsTests. Select the plan in an appropriate workspace scheme and run the supported platform configuration. The plan lists SBJStructuredAITests disabled while its consumer integration is unavailable; independent native model evaluations belong to its own package plan. Disabling a test target is not a guarantee that an aggregate build excludes its library. Use independent package schemes if an unfinished consumer prevents aggregate compilation.

Keep plan target names and container paths aligned with package manifests and workspace references. Keep deterministic regression tests separate from probabilistic model evaluations. Run the native Swift/Xcode toolchain required by each package; a manifest or syntax check does not establish successful native compilation or execution.

Structural transaction regression tests belong to `SBJStructureTests`; no new test target or workspace dependency is required. Semantic addressing and member continuity tests belong to `SBJStructuredSemanticsTests`. Consumer tests establish their own integration, authorization presentation and outcome handling rather than reimplementing the coordinator. The existing consumer test exclusion remains applicable until its integration is restored.
