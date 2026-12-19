# Power controls and Circuit Cube composition

A requested level, a completed write and a measured level answer three different questions. The app can show a requested motor setting even when the device has no speed sensor. A battery reading has a different lifetime and does not establish that the motor moved.

## Follow a request

1. The app selects a [wiring declaration](../IoTExplorer/Shared/SampleCatalog.swift) in Swift. Its repository registers the Cube service once. Discovery builds a [CubeFacility](../Sources/IoTFacilities/CircuitCube/CubeFacility.swift) with manual activation.
2. Selecting an entry opens a fresh CubeSession. The session owns a vendor adapter, one [PowerChannel](../Sources/IoTFacilities/PowerChannel.swift) per logical control and a [BatteryMonitor](../Sources/IoTFacilities/BatteryMonitor.swift).
3. The scrub control, Crown and step buttons write percentages to the same channel. A motor accepts signed percentages. Lighting accepts zero through 100. Finite requests clip to the appropriate range. Unavailable channels and nonfinite requests are rejected before changing state.
4. The selected threshold maps small motor requests to zero. The gauge retains the requested percentage and shows Idle. At the threshold the output is active. The Cube adapter converts calibrated percent to a signed value by multiplying by 255, dividing by 100 and truncating toward zero.
5. Each logical output sends one dictionary of physical ports with one stable replacement key. Different outputs have independent keys. A late reply for an older request cannot overwrite the current delivery result.

## Control and feedback

[ControlRequesting and ControlledProperty](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift) share the control setter. Existing conformers retain their control, feedback and reset API. A write-only channel can implement ControlRequesting alone.

| Observation | Meaning |
| --- | --- |
| feedbackOrigin unavailable | No identified reading. The original feedback property can still contain its default. |
| local | A local model mirrored a request. |
| returned | The sending closure supplied a value. |
| received | The feedback path supplied a decodable value. An identical incoming confirmation can establish this provenance without another command. |
| reportedFeedback | The received value when available. A device report may be an echo. Its physical meaning depends on the device. |
| delivery | The latest request is idle, pending or completed with a transport-specific result. Inspect the result for failure, replacement, timeout, acknowledgement or response. |

The first valid incoming sample still seeds control when no encoded command exists. Later feedback preserves independent requested state. Identical encoded controls remain suppressed by TransformedProperty. A capability can read a measured value with a feedback closure. The Cube wiring leaves this absent. A UART response never becomes a synthetic measurement.

## Select the hardware before building

Edit only CubeSetup.selected and rebuild. There is no runtime configuration editor. The [wiring initializer](../Sources/IoTFacilities/CircuitCube/CubeWiring.swift) checks key uniqueness, calibration, port ownership and inversion when the app constructs the browser, before it starts discovery. Invalid static application configuration fails at startup. Other consumers can catch the thrown validation error.

| Profile | Output mapping |
| --- | --- |
| train (default) | Motor A, idle below 25 percent magnitude. B and C share a lighting command. |
| independent | A and B are independent signed motors. C is unused. |
| coordinated | A and B share one drive command with B reversed. C is unused. |
| lighting | A and B+C are independent lighting groups. |

Omit a port to leave it out of ordinary commands. An empty output list permits a monitoring-only profile. The legacy device-wide stop remains device-wide. The names, keys and roles are application choices. IoTFacilities composes the vendor adapters with the shared control and session APIs.

## Stop and release

All Off submits an ordinary zero for every configured output, including an output already at zero. Each uses the same key as manual adjustment. Another adjustment can replace a waiting zero while controls remain enabled.

Before releasing a connected entry, call beginShutdown(), retain the session and await the returned task's value. The method submits the ordinary zeros synchronously, locks out further power changes and starts the vendor-wide stop exchange. Only then should the host call entry.disconnect(). A failed exchange or a lost link cannot confirm the physical result. The repository's generic disconnect and removal hooks cannot perform an awaited safety stop on their own.

The app follows this sequence for explicit Disconnect and background handling of every retained connected Cube. On Watch, Back also stops and releases its device. On other platforms, Back and switching selection leave existing devices operating. A disconnected session discards pending readings and control state. The next connection starts fresh. 

[Facility lifecycle](Facilities.md) · [Testing](Testing.md)

## Idle calibration

Cube motors expose an adjustable threshold for this connection. Adjust it independently of the current speed. A changed threshold reapplies a nonzero request through the same replacement key, without changing requested speed; when the request is zero, it leaves any pending stop untouched. Lowering the threshold can energize the motor immediately. PF motors retain fixed calibration. A new session restores the wiring default. Delivery reflects the last transport result. Measured output stays absent unless a feedback provider supplies it.

## Reviewing All Off

The [system assistant](../IoTExplorer/IoTExplorer/Assistant/SystemAssistantBar.swift) uses the repository-wide report. The All Off command is declared only on SystemStatus. Direct invocation throws. Only the reviewed host can authorize dispatch. FacilitySystem checks that the entire report still matches before issuing ordinary zeros. Each device may respond independently. The separate disconnect path retains the Cube shutdown exchange.
