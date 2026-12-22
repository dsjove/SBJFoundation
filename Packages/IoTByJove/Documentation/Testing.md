# Verification

Run `swift test` from the package directory using the Swift tools and sibling packages declared in [Package.swift](../Package.swift). In Xcode use the shared package scheme or the umbrella test plan. The base product alone does not cover the other layers.

| Test target | Owning guide |
| --- | --- |
| IoTByJoveTests, IoTByJoveMacrosTests | [Transport and generated property factories](IoTByJove/Testing.md) |
| IoTVendorsTests | [Vendor adapters](IoTVendors/Testing.md) |
| IoTFacilitiesTests | [Equipment composition](IoTFacilities/Testing.md) |
| IoTAITests | [Assistant information source](IoTAI/Testing.md) |

IoT Explorer is the application-level acceptance test for framework API usability and real operations, not a package unit-test target. Follow the [Explorer acceptance sequence](IoTExplorer/Testing.md) on each supported device. Automated transport and adapter fixtures verify deterministic behavior, not physical response, radio conditions or model inference. Record toolchain, firmware and observable results for hardware checks. Use unloaded motors and confirm physical stop before disconnecting. Never treat a successful write or assistant dispatch as physical proof.

See the [shared testing strategy](../../../Documentation/Testing.md) and [coding standards](../../../Documentation/CodingStandards.md#testing-philosophy).
