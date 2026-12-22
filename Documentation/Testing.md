# Testing SBJFoundation

Open [SBJFoundation-Testing.xcworkspace](../SBJFoundation-Testing.xcworkspace) and select the shared [Testing.xctestplan](../Testing.xctestplan) in a workspace scheme. Each library also has its own package tests. Use the package scheme to isolate a failure or test a smaller set of dependencies. Use the toolchain required by the selected manifest and a supported Apple destination.

The shared plan includes the package regression targets, including `SBJStructuredAITests`. Run native model evaluations through the AI package’s own plan and keep probabilistic evaluations separate from deterministic tests.

The shared plan includes SBJGaugeTests for gauge models and control behavior. See the [package guide](../Packages/SBJGauge/Documentation/Testing.md) for visual checks.

## Device communication

The umbrella selects only the base IoT product. The shared plan currently includes four IoT test targets; `IoTAITests` is not included. Run that target separately using its package scheme. Consult the [IoT verification guide](../Packages/IoTByJove/Documentation/Testing.md) for automated and hardware acceptance scope.

## Structural and semantic behavior

Use SBJStructure’s shared recipe and edge samples for structural tests. Structural transactions belong in `SBJStructureTests`. Semantic addressing and member continuity belong in `SBJStructuredSemanticsTests`. Consumers test their own integration, authorization presentation and outcome handling.

When package membership changes, check the umbrella manifest, workspace references, test target names and plan container paths together.
