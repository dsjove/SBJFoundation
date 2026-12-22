# Testing SBJFoundation

Open [SBJFoundation-Testing.xcworkspace](../SBJFoundation-Testing.xcworkspace) and select the shared [Testing.xctestplan](../Testing.xctestplan) in a workspace scheme. Each library also has its own package tests. Use the package scheme to isolate a failure or test a smaller set of dependencies. Use the toolchain required by the selected manifest and a supported Apple destination.

The shared plan includes the package regression targets, including `SBJStructuredAITests`. Run native model evaluations through the AI package’s own plan and keep probabilistic evaluations separate from deterministic tests.

The shared plan includes SBJGaugeTests for gauge models and control behavior. See the [package guide](../Packages/SBJGauge/Documentation/Testing.md) for visual checks.

## Device communication

Select all five targets for [IoTByJove](../Packages/IoTByJove/README.md). The umbrella selects only its base product, so a successful umbrella build alone gives no coverage of the facility or vendor adapters.

| Target | What the tests exercise |
| --- | --- |
| `IoTByJoveTests` | Device addresses, packing, control and feedback, BLE subscriptions, UART ordering, RFID sampling and HTTP throttling |
| `IoTFacilitiesTests` | Discovery, ownership, structural reports, Cube and Power Functions integration |
| `IoTVendorsTests` | Circuit Cube identifiers, Power Functions command bytes and identity conversion |
| `IoTAITests` | Read-only installation documents, topology revisions and shared semantic navigation against actual facilities |
| `IoTByJoveMacrosTests` | Compile the annotation through the public module and verify generated factories using a recording transport |

Use the [package verification guide](../Packages/IoTByJove/Documentation/Testing.md) to distinguish automated checks from peripheral and network checks.

## Structural and semantic behavior

Use SBJStructure’s shared recipe and edge samples for structural tests. The Chair in the [semantic hierarchy](SemanticHierarchy.md) illustrates concepts only. Structural transactions belong in `SBJStructureTests`. Semantic addressing and member continuity belong in `SBJStructuredSemanticsTests`. Consumers test their own integration, authorization presentation and outcome handling.

When package membership changes, check the umbrella manifest, workspace references, test target names and plan container paths together.
