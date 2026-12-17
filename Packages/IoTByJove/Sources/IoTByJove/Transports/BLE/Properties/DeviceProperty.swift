/// Generates a main-actor BLE property factory beside a static device address.
/// Import IoTByJove at the use site. Each factory call returns a new subscription.
@attached(peer, names: suffixed(Property))
public macro DeviceProperty() = #externalMacro(module: "IoTByJovePlugin", type: "DevicePropertyMacro")
