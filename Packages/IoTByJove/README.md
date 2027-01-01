# IoTByJove

Discover, communicate with and operate connected equipment. Use the layer that matches what your application knows: a communication endpoint, a product, or a configured system of equipment. AI is an optional consumer of those same capabilities, not a second control implementation.

| Layer / SwiftPM product | What you work with | Start here |
| --- | --- | --- |
| 1. `IoTByJove` | Devices, discovery, addresses, transport, requested values and feedback | [Transport interfaces](Documentation/IoTByJove/PublicInterfaces.md) |
| 2. `IoTVendors` | A particular product's protocol and typed operations | [Vendor adapters](Documentation/IoTVendors/VendorAdapters.md) |
| 3. `IoTFacilities` | Your installed equipment, component groups, shared connections and views | [Facilities](Documentation/IoTFacilities/Facilities.md) |
| 4. `IoTAI` | Optional structural discovery and live assistant integration | [Assistant integration](Documentation/IoTAI/AI.md) |

Higher layers depend on lower layers; none of the first three requires an assistant. Select the appropriate products in [Package.swift](Package.swift). The following examples run on the main actor.

## 1. Communicate with a device

For a standard BLE battery service there is no need to create a vendor or facility abstraction.

```swift
import IoTByJove

let client = BLEClient(services: [BLEServiceIdentity(standard: .battery)])
client.scanning = true
```

Retain the client and observe its `devices`. Connect a selected device, wait for the ready state, then request or subscribe to characteristics:

```swift
device.connect()
// After observing device.connectionState == .connected:
let level = device.service.characteristic(.batteryLevel)
device.request(value: level)
```

Use `DeviceAddress` and `BLECharacteristicIdentity` to identify endpoints, `IoTSerializable` for wire values, and `ControlledProperty` when an operation must distinguish a requested value from actual feedback. Bluetooth and Bonjour are separate transport implementations of shared discovery concepts. See [transport architecture](Documentation/IoTByJove/Architecture.md) for ownership and delivery.

## 2. Operate a known product

Choose the vendor adapter instead of constructing product-specific messages in the app. For example, discover Circuit Cubes using their service and construct the adapter around a selected device.

```swift
import IoTByJove
import IoTVendors

let client = BLEClient(services: [CircuitCube.Service])
client.scanning = true
// After discovery, with the selected device:
let cube = CircuitCube(device: device)
cube.connect()
// After observing the connected state:
cube.requestPower([.a: 100])
```

Keep the adapter and its scanner alive. Use the adapter's explicit stop and disconnect operations when finished. Use `await cube.allOff()` before disconnecting when the hardware is operating; its result is protocol evidence, not a measured physical stop. A request is not evidence of a measured result. The [vendor guide](Documentation/IoTVendors/VendorAdapters.md) explains Circuit Cubes, Jove BLE, Arduino, Power Functions and ESP adapters.

## 3. Build facilities

A **facility** is an application-defined unit of equipment that can be independently selected and operated. A device can supply multiple facilities, or one facility can combine several devices.

### Register a ready-made facility and choose its view

```swift
import IoTFacilities
import IoTVendors

let repository = FacilityRepository()
let wiring = try CircuitCubeWiring([
	.init("drive", title: "Drive", role: .motor(idlePercent: 25), ports: [.a]),
	.init("lights", title: "Lights", role: .lighting, ports: [.b, .c])
])

repository.addBLE([
	.init(CircuitCube.Service) { device in
		CircuitCubeFacility(device: device, wiring: wiring)
			.presented(controls: CircuitCubeControls.init)
	}
])
repository.setScanning(true)
```

The registration list determines which services to discover and how to construct equipment. Browse `repository.facilities` (or use `FacilityBrowser` for a BLE-oriented browser). Select a `FacilityEntry` and call `entry.connect()`. Observe its connection state; call `entry.disconnect()` when the entry no longer needs the link, after any required stop exchange. The selected views receive the concrete model and a `FacilityViewContext`, without requiring a central type switch.

### Compose your own equipment

Declare the actual components of a station as an ordinary Swift type:

```swift
import IoTByJove
import IoTVendors
import IoTFacilities

@MainActor
struct StationComponents {
	let matrix: ArduinoDisplay
	let reader: BLERFIDProducer
}

let session = BLEComponentSession(device: device) { scope in
	StationComponents(
		matrix: scope.matrix(),
		reader: scope.rfid(at: readerAddress)
	)
}
```

Here `device` and `readerAddress` come from your installation's registered BLE service and firmware configuration. Create the session inside the registration factory. To present one facility, return:

```swift
session.facility()
	.presentedComponents { components, context in
		ArduinoMatrixControls(display: components.matrix, context: context)
		RFIDReaderView(reader: components.reader)
	}
```

Alternatively, return two expressions from that same factory to make the matrix and reader independently selectable. Supply stable, distinct role IDs from your installation configuration:

```swift
session.facility(id: matrixID, title: "Display", components: \.matrix)
	.presentedComponents { matrix, context in
		ArduinoMatrixControls(display: matrix, context: context)
	}

session.facility(id: readerID, title: "Reader", components: \.reader)
	.presentedComponents { reader, _ in
		RFIDReaderView(reader: reader)
	}
```

Both facilities share the physical session. The last active owner releases the connection. Grouping and view selection are compile-time Swift composition; discovered device availability is runtime state. For hardware requiring an awaited stop, the host must perform that operation before releasing the link.

### Understand the facility concepts

| Concept | Responsibility |
| --- | --- |
| `Facility` | Operational identity and lifecycle of a logical unit of equipment |
| `ComponentFacility` | A facility backed by an application's typed component model |
| `BLEComponentSession` / `BLEComponentScope` | One physical session and the factories/cleanup for its current components |
| `FacilityRegistration` / `FacilityBuilder` | Discover a matching device and return one or more logical facilities |
| `FacilityGroup` | Typed view of discovered models and installation registration rules |
| `FacilityDefinition` | A facility with its chosen presentation; access the model as `definition.facility` |
| `FacilityRepository` / `FacilityEntry` | Observable discovery collection and selectable runtime entries with independent leases; access the model as `entry.facility` |
| `FacilityConnection` | Shared physical ownership; combine links for multi-device installations |
| `FacilityDefinition` / `FacilityViewContext` | Typed presentation builders and host-supplied operations |
| `FacilitySystem` | Cached system reports and coordinated stop requests, independent of AI |

The [facility guide](Documentation/IoTFacilities/Facilities.md) covers several peripherals in one facility, matching rules, identity, and lifetime. [Presentation](Documentation/IoTFacilities/Presentation.md) shows reusable views, [power capabilities](Documentation/IoTFacilities/PowerCapabilities.md) covers calibrated output control, and [Power Functions](Documentation/IoTFacilities/PowerFunctions.md) covers indirect transport.

### Assemble an application

Use [BLEFacilityHost](Sources/IoTFacilities/Hosting/BLEFacilityHost.swift) for connection selection, lifecycle, discovery and reset; supply an installation implementing its configuration contract and a rebuild closure. Use [BLEFacilityNavigationView](Sources/IoTFacilities/Presentation/Facility/BLEFacilityNavigationView.swift) or assemble your own browser, selected facility controls and reports. Persistence remains your application's responsibility. Inject an optional [facility registry](Documentation/IoTFacilities/Registration.md) to associate durable logical identities, labels, RFID tags and images without changing the composition model. The host records time-stamped events without requiring AI.

A docking sensor can be a standalone `DockingFacility` or a member of a larger station. Supply the firmware address and decoding policy using the scoped `docking(at:decode:)` factory, and choose `DockingStatusView` for its presentation. [Explorer's station configuration](IoTExplorer/Equipment/StationRegistration.swift) demonstrates a station built from an Arduino matrix, RFID reader, optional PF route and docking feedback.

## 4. Add AI only if you need it

Select `IoTAI` for an assistant. A structured installation configuration supplies its actual facilities to SBJStructuredAI using `host.informationSource()`. Typed `FacilityGroup` declarations retain structural vocabulary independently of discovery. The integration supports resolution, description, reading and prospectively validated live property assignment through shared tools. The application selects tool scope and traversal order; the host admits each live change. See the [AI guide](Documentation/IoTAI/AI.md). Neither discovery nor presentation requires AI.

## Arduino firmware

The [Arduino directory](Arduino/README.md) contains the migrated Train Station firmware, its dependencies, build/upload commands and host tests. See the [station protocol and review](Documentation/Arduino/Station.md).

## Find the implementation

- [Transport source](Sources/IoTByJove): `Core` contains common contracts; `Transports` contains BLE, Bonjour and HTTP; `Devices` contains transport-independent RFID values.
- [Vendor source](Sources/IoTVendors): folders by product/protocol.
- [Facility source](Sources/IoTFacilities): [Discovery](Sources/IoTFacilities/Discovery), [Composition](Sources/IoTFacilities/Composition), [Connection](Sources/IoTFacilities/Connection), [Equipment](Sources/IoTFacilities/Equipment), [Power](Sources/IoTFacilities/Power), [RFID](Sources/IoTFacilities/RFID), [Reporting](Sources/IoTFacilities/Reporting) and [Presentation](Sources/IoTFacilities/Presentation). Start with the [Facility contract](Sources/IoTFacilities/Facility.swift).
- [Assistant source](Sources/IoTAI): optional integration.
- [Explorer configuration](IoTExplorer/Composition/ExplorerConfiguration.swift) and [station components](IoTExplorer/Equipment/StationComponents.swift): real application composition examples, not framework requirements. Explorer serves as the hands-on acceptance test for API usability and equipment operation. Open the [sample project](IoTExplorer/IoTExplorer.xcodeproj) with compatible Xcode and sibling packages.
- [Tests](Tests): organized by target and corresponding source concepts, with cross-cutting integration tests.

Read [the domain problem](Documentation/DomainProblem.md) for the design trade-offs.

## Documentation

- [Structural modeling](Documentation/StructuralModeling.md) — content, equivalence, exclusions and operation boundaries.
- [Architecture](Documentation/Architecture.md) — product responsibilities and integration boundaries.
- [Future architecture](Documentation/FutureArchitecture.md) — proposed integrations, not supported guarantees.
- [Testing](Documentation/Testing.md) — automated and hardware verification.
- **IoTByJove:** [transport architecture](Documentation/IoTByJove/Architecture.md), [public interfaces](Documentation/IoTByJove/PublicInterfaces.md), [device property factories](Documentation/IoTByJove/DeviceProperty.md), [transport testing](Documentation/IoTByJove/Testing.md).
- **IoTVendors:** [adapter contracts](Documentation/IoTVendors/VendorAdapters.md), [Circuit Cubes protocol](Documentation/IoTVendors/Circuit%20Cubes.pdf), [vendor testing](Documentation/IoTVendors/Testing.md).
- **IoTFacilities:** [facility registration and ownership](Documentation/IoTFacilities/Facilities.md), [installation registry](Documentation/IoTFacilities/Registration.md), [power capabilities](Documentation/IoTFacilities/PowerCapabilities.md), [Power Functions composition](Documentation/IoTFacilities/PowerFunctions.md), [presentation](Documentation/IoTFacilities/Presentation.md), [facility testing](Documentation/IoTFacilities/Testing.md).
- **IoTAI:** [assistant integration](Documentation/IoTAI/AI.md), [assistant testing](Documentation/IoTAI/Testing.md).
- **IoT Explorer:** [sample integration](Documentation/IoTExplorer/Explorer.md), [application acceptance](Documentation/IoTExplorer/Testing.md).

Contributors: [package instructions](AGENTS.md) and [shared coding standards](../../Documentation/CodingStandards.md).
