# IoTByJove

Discover nearby equipment, communicate with devices and distinguish requested control from observed feedback. Shared transport and facility infrastructure keeps applications from duplicating discovery, connection, subscription and command handling for every vendor. See [the domain problem](Documentation/DomainProblem.md) for the trade-offs.

| Product | Choose it for |
| --- | --- |
| IoTByJove | BLE and Bonjour discovery, HTTP throttling, RFID sampling, device properties, codecs and structural transport values and live device models |
| IoTVendors | Circuit Cube, Power Functions, Jove BLE, Arduino and ESP adapters |
| IoTFacilities | Logical equipment, shared connection ownership, power controls, reports and reusable SwiftUI presentation |
| IoTAI | Optional assistant integration with reviewed facility management and stop operations |

Use the lowest layer appropriate to the application. A single known device may need only a transport or vendor adapter. Configured equipment and multi-device applications benefit from the facility repository. Select IoTAI only where an assistant is useful.

## Example

```swift
import IoTByJove
import IoTVendors

@MainActor
func discoverCubes() -> BLEClient {
	let client = BLEClient(services: [CircuitCube.Service])
	client.scanning = true
	return client
}
```

Retain the client while using its devices. Discovery alone does not establish readiness. For composed equipment and shared connection lifetimes, use the [facility factory](Documentation/IoTFacilities/Facilities.md).

The [manifest](Package.swift) defines the supported platform versions and Foundation dependencies. The umbrella selects the base product; consumers can select additional products directly. Open the [Explorer sample](IoTExplorer/IoTExplorer.xcodeproj) with compatible Xcode and sibling packages to see application integration. On supported devices it demonstrates discovery, independent control and feedback, inspection, RFID, and optional assistance.

## Documentation

- [Architecture](Documentation/Architecture.md) — product responsibilities and integration boundaries.
- [Future architecture](Documentation/FutureArchitecture.md) — proposed integrations, not supported guarantees.
- [Testing](Documentation/Testing.md) — automated and hardware verification.
- **IoTByJove:** [transport architecture](Documentation/IoTByJove/Architecture.md), [public interfaces](Documentation/IoTByJove/PublicInterfaces.md), [device property factories](Documentation/IoTByJove/DeviceProperty.md), [transport testing](Documentation/IoTByJove/Testing.md).
- **IoTVendors:** [adapter contracts](Documentation/IoTVendors/VendorAdapters.md), [Circuit Cubes protocol](Documentation/IoTVendors/Circuit%20Cubes.pdf), [vendor testing](Documentation/IoTVendors/Testing.md).
- **IoTFacilities:** [facility registration and ownership](Documentation/IoTFacilities/Facilities.md), [power capabilities](Documentation/IoTFacilities/PowerCapabilities.md), [Power Functions composition](Documentation/IoTFacilities/PowerFunctions.md), [presentation](Documentation/IoTFacilities/Presentation.md), [facility testing](Documentation/IoTFacilities/Testing.md).
- **IoTAI:** [assistant integration](Documentation/IoTAI/AI.md), [assistant testing](Documentation/IoTAI/Testing.md).
- **IoT Explorer:** [sample integration](Documentation/IoTExplorer/Explorer.md), [application acceptance](Documentation/IoTExplorer/Testing.md).

Contributors: [package instructions](AGENTS.md) and [shared coding standards](../../Documentation/CodingStandards.md).
