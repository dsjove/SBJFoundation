# Device property factories

Declare a static address once and build a separate BLE property for each connected device. Select the IoTByJove product.

## Example

```swift
import IoTByJove

@MainActor
enum Motor {
	@DeviceProperty
	static let power = DeviceAddress(component: EmptyComponent(2), category: EmptyCategory(3))
}

@MainActor
func bindPower(to device: BLEDevice) -> BLEProperty<ScaledTransformer<Int8>> {
	Motor.powerProperty(on: device, transformer: ScaledTransformer<Int8>(127), defaultValue: 0)
}
```

The numeric address is illustrative. Use the address and scale specified by the device. Retain the returned property for the lifetime of the subscription.

## Address and lifetime

Apply `@DeviceProperty` to one initialized static constant of type `DeviceAddress` on a main-actor type. The generated function appends `Property` to the identifier. It forwards the device, transformer and explicit default to a new `BLEProperty` on the main actor. The transformer’s encoded value must conform to `IoTSerializable`. BLEProperty is a constrained type alias of TransformedProperty; the Bluetooth initializer attaches the feedback subscription to the same live controlled property. Both names use the same structural definition.

The base address supplies the component, category and subcategory. The factory replaces its channel with the standard control and feedback channels. For shared characteristics or custom layouts, construct [BLEProperty](../../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift) directly.

The declaration creates no subscription. Each call creates an independent property and installs its feedback subscription. Avoid calling the factory from a computed getter or a frequently evaluated view body.

[Compiler implementation](../../Sources/IoTByJovePlugin/DevicePropertyMacro.swift)
