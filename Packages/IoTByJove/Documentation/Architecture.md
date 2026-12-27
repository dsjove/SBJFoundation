# Package architecture

IoTByJove separates communication from vendor protocols, configured equipment and assistant integration. Select the lowest product that provides the behavior an application needs.

| Product | Responsibility |
| --- | --- |
| IoTByJove | Transport, discovery, binary serialization, structural value definitions and observable control/feedback contracts |
| IoTVendors | Vendor protocol interpretation using the base transport |
| IoTFacilities | Typed scanner registration, typed component composition, shared connection ownership, structural reports and equipment controls |
| IoTAI | Live installation information source and optional assistant presentation |

The [manifest](../Package.swift) owns the dependency graph and platform settings. The compiler plugin generates device-property factories and configuration output collections. The base and vendor targets do not depend on facility presentation or model inference. IoTByJove introduces SBJLocalization and SBJStructure for nomenclature, typed metadata and explicit value validation. IoTVendors uses the same dependencies for its protocol values and live adapter metadata. IoTFacilities composes those values and integrates SBJGauge; IoTAI integrates SBJStructuredAI on supported platforms. SwiftPM resolves dependencies at package scope.

The application chooses services, facility composition, access permissions, persistence and connection lifetime. A discovery does not establish readiness or authorize a command. A transport completion is distinct from observed feedback and physical results. Diagnostic reports contain detached values; the assistant source observes the actual structured installation and permits prospectively validated live assignments without a detached document or device-specific command handler. Facility adapters contribute cached operational observations and route eligibility through the facility reporting contract; the system report does not need vendor-specific branches.

Read [transport architecture](IoTByJove/Architecture.md), [facility ownership](IoTFacilities/Facilities.md) and [assistant integration](IoTAI/AI.md) for the corresponding boundaries.

```mermaid
flowchart TD
    AI[IoTAI] --> Facilities[IoTFacilities]
    AI --> Vendors[IoTVendors]
    AI --> Transport[IoTByJove]
    Facilities --> Vendors
    Facilities --> Transport[IoTByJove]
    Vendors --> Transport
    Transport --> Plugin[IoTByJovePlugin]
    Facilities --> Plugin
```

Arrows show internal target dependencies; external dependencies are omitted.

## Where responsibilities live

The [source tree](../Sources) follows the dependency graph. Transport-neutral addresses, serialization, properties, discovery and connection state are in `IoTByJove/Core`. Platform-specific implementations are in `IoTByJove/Transports`; device values independent of those transports are in `IoTByJove/Devices`. Each vendor directory owns its protocol operations. The facilities target uses separate domains for application-level equipment:

| Area | Owns |
| --- | --- |
| [Discovery](../Sources/IoTFacilities/Discovery) | Registration rules, repository, definitions, entries and typed installation groups |
| [Composition](../Sources/IoTFacilities/Composition) | Typed groups, component scopes and sessions, resolution |
| [Connection](../Sources/IoTFacilities/Connection) | Shared physical leases and device-backed facility contracts |
| [Equipment](../Sources/IoTFacilities/Equipment) | Ready-to-use facility models for supported equipment |
| [Power](../Sources/IoTFacilities/Power) and [RFID](../Sources/IoTFacilities/RFID) | Reusable application capabilities independent of the browser |
| [Hosting](../Sources/IoTFacilities/Hosting) | Optional BLE lifecycle coordination and bounded event log |
| [Reporting](../Sources/IoTFacilities/Reporting) | Cached operational status and the system report/stop coordinator |
| [Presentation](../Sources/IoTFacilities/Presentation) | SwiftUI controls, grouped by the model they present |

The [README](../README.md) illustrates consumer entry points at each layer. The source tree, not a separate API inventory, is the implementation map.
