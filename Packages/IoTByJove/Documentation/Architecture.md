# Package architecture

IoTByJove separates communication from vendor protocols, configured equipment and assistant integration. Select the lowest product that provides the behavior an application needs.

| Product | Responsibility |
| --- | --- |
| IoTByJove | Transport, discovery, binary serialization, structural value definitions and observable control/feedback contracts |
| IoTVendors | Vendor protocol interpretation using the base transport |
| IoTFacilities | Typed scanner registration, logical equipment, shared connection ownership, structural reports and equipment controls |
| IoTAI | Detached assistant projections, exact target routing and reviewed command integration |

The [manifest](../Package.swift) owns the dependency graph and platform settings. The compiler plugin generates device-property factories and configuration output collections. The base and vendor targets do not depend on facility presentation or model inference. IoTByJove introduces SBJLocalization and SBJStructure for nomenclature, typed metadata and explicit value validation. IoTFacilities composes those values and integrates SBJGauge; IoTAI integrates SBJStructuredAI on supported platforms. SwiftPM resolves dependencies at package scope.

The application chooses services, facility composition, access permissions, persistence and connection lifetime. A discovery does not establish readiness or authorize a command. A transport completion is distinct from observed feedback and physical results. Structural snapshots contain detached values and cannot operate peripherals.

Read [transport architecture](IoTByJove/Architecture.md), [facility ownership](IoTFacilities/Facilities.md) and [assistant integration](IoTAI/AI.md) for the corresponding boundaries.
