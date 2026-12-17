# API reference

Source-linked declarations from the [package sources](../Sources). Follow each link for the full signature, availability, constraints and comments. This index includes explicit public declarations and selected protocol and extension members. Inherited and generated members may be absent. See [Public interfaces](PublicInterfaces.md) for examples.

## IoTByJove

### [IoTByJove/Core/Addressing/DeviceAddress.swift](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift)

- `public struct DeviceAddress: IoTPackable, Hashable, CustomStringConvertible` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L3))
- `public let component: DeviceComponent` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L4))
- `public let category: DeviceCategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L5))
- `public let subCategory: DeviceSubcategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L6))
- `public let channel: DeviceChannel` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L7))
- `public let bitValue: UInt32` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L8))
- `public var packedSize: Int` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L10))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L13))
- `public init()` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L17))
- `public init(component: DeviceComponent = EmptyComponent(), category: DeviceCategory = EmptyCategory(), subCategory: DeviceSubcategory = EmptySubCategory(), channel: DeviceChannel = PropertyChannel.property)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L25))
- `public func apply(channel: DeviceChannel) -> DeviceAddress` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L37))
- `public static func == (lhs: DeviceAddress, rhs: DeviceAddress) -> Bool` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L45))
- `public func hash(into hasher: inout Hasher)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L49))
- `public var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddress.swift#L53))

### [IoTByJove/Core/Addressing/DeviceAddressComponents.swift](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift)

- `public protocol DeviceComponent: CustomStringConvertible` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L3))
- `var rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L4))
- `public extension DeviceComponent` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L7))
- `var bitValue: UInt32` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L8))
- `var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L12))
- `public struct EmptyComponent: DeviceComponent` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L17))
- `public let rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L18))
- `public init(_ v: UInt8 = 0x00)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L19))
- `public protocol DeviceCategory: CustomStringConvertible` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L22))
- `var rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L23))
- `public extension DeviceCategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L26))
- `var bitValue: UInt32` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L27))
- `var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L31))
- `public struct EmptyCategory: DeviceCategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L36))
- `public let rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L37))
- `public init(_ v: UInt8 = 0x00)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L38))
- `public protocol DeviceSubcategory: CustomStringConvertible` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L41))
- `var rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L42))
- `public extension DeviceSubcategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L45))
- `var bitValue: UInt32` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L46))
- `var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L50))
- `public struct EmptySubCategory: DeviceSubcategory` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L55))
- `public let rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L56))
- `public init(_ v: UInt8 = 0x00)` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L57))
- `public protocol DeviceChannel: CustomStringConvertible` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L60))
- `var rawValue: UInt8` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L61))
- `public extension DeviceChannel` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L64))
- `var bitValue: UInt32` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L65))
- `var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L69))
- `public enum PropertyChannel: UInt8, DeviceChannel` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L75))
- `public var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L80))
- `public enum UARTChannel: UInt8, DeviceChannel` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L92))
- `public var description: String` ([source](../Sources/IoTByJove/Core/Addressing/DeviceAddressComponents.swift#L97))

### [IoTByJove/Core/Communication/DeviceSubscription.swift](../Sources/IoTByJove/Core/Communication/DeviceSubscription.swift)

- `public final class DeviceSubscription` ([source](../Sources/IoTByJove/Core/Communication/DeviceSubscription.swift#L3))
- `public init(cancellation: @escaping @MainActor () -> Void)` ([source](../Sources/IoTByJove/Core/Communication/DeviceSubscription.swift#L6))
- `public func cancel()` ([source](../Sources/IoTByJove/Core/Communication/DeviceSubscription.swift#L10))

### [IoTByJove/Core/Discovery/ConnectionState+Symbol.swift](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift)

- `public extension ConnectionState` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L3))
- `var symbol: SBJSymbol` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L4))

**extension ConnectionState: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L17))
- `public var stateNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L19))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L27))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L28))

**extension ConnectionProgress: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L32))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L34))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L43))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L44))

**extension ConnectionError.Reason: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L48))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L50))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L63))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L64))

**extension ConnectionError: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L68))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L70))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L74))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Core/Discovery/ConnectionState+Symbol.swift#L75))

### [IoTByJove/Core/Discovery/DeviceScanning.swift](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift)

- `public enum ConnectionState: Hashable, Sendable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L11))
- `public var isDisconnected: Bool` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L16))
- `public enum ConnectionProgress: String, Hashable, Sendable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L23))
- `public struct ConnectionError: LocalizedError, Hashable, Sendable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L31))
- `public enum Reason: String, Hashable, Sendable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L32))
- `public let reason: Reason` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L43))
- `public let progress: ConnectionProgress?` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L44))
- `public let domain: String?` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L45))
- `public let code: Int?` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L46))
- `public let diagnostic: String?` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L47))
- `public init(_ reason: Reason, progress: ConnectionProgress? = nil, underlying: (any Error)? = nil)` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L49))
- `public var errorDescription: String?` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L62))
- `public protocol DeviceIdentifiable: Identifiable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L65))
- `var id: UUID` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L66))
- `public protocol DeviceScanning: AnyObject` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L70))
- `var scanning: Bool` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L71))
- `public protocol DeviceScanner: DeviceScanning` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L75))
- `associatedtype Device: DeviceIdentifiable` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L76))
- `var devices: [Device]` ([source](../Sources/IoTByJove/Core/Discovery/DeviceScanning.swift#L77))

### [IoTByJove/Core/Nomenclature/IoTNomenclature.swift](../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift)

- `public enum IoTNomenclature: SBJNomenclatureSet` ([source](../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift#L4))
- `public static let all: [String: SBJNomenclature]` ([source](../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift#L5))

**extension RFIDDetection: SBJNomenclatureProviding**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift#L66))

**extension SampledRFIDDetection: SBJNomenclatureProviding**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Core/Nomenclature/IoTNomenclature.swift#L70))

### [IoTByJove/Core/Properties/ControlledProperty.swift](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift)

- `public protocol ControlledProperty: Identifiable, AnyObject` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L12))
- `associatedtype Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L13))
- `var id: UUID` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L15))
- `var control: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L16))
- `var feedback: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L17))
- `func reset()` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L18))
- `public final class LocalControlledProperty<Published>: ControlledProperty` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L23))
- `public nonisolated let id` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L24))
- `public init(defaultValue: Published)` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L27))
- `public var control: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L33))
- `public private(set) var feedback: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L37))
- `public func reset()` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L39))
- `public class TransformedProperty<T: ValueTransforming>: ControlledProperty` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L46))
- `public typealias Published = T.Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L47))
- `public typealias Encoded = T.Encoded` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L48))
- `public nonisolated let id` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L50))
- `public let sendControl: ((Encoded) -> Encoded?)?` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L51))
- `public let transformer: T` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L52))
- `public let defaultValue: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L53))
- `public private(set) var encodedControl: Encoded?` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L55))
- `public private(set) var encodedFeedback: Encoded?` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L56))
- `public init(sendControl: ((Encoded) -> Encoded?)?, transformer: T, defaultValue: Published)` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L58))
- `public var control: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L70))
- `public private(set) var feedback: Published` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L74))
- `public func reset()` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L76))
- `public func issueControl(_ oldValue: Published)` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L83))
- `public func receiveFeedback(encodedValue: Encoded?)` ([source](../Sources/IoTByJove/Core/Properties/ControlledProperty.swift#L94))

### [IoTByJove/Core/Properties/IdentityTransformer.swift](../Sources/IoTByJove/Core/Properties/IdentityTransformer.swift)

- `public struct IdentityTransformer<Value: Equatable>: ValueTransforming` ([source](../Sources/IoTByJove/Core/Properties/IdentityTransformer.swift#L1))
- `public init()` ([source](../Sources/IoTByJove/Core/Properties/IdentityTransformer.swift#L2))
- `public func encode(_ value: Value) -> Value` ([source](../Sources/IoTByJove/Core/Properties/IdentityTransformer.swift#L4))
- `public func decode(_ value: Value, previous: Value?) -> Value?` ([source](../Sources/IoTByJove/Core/Properties/IdentityTransformer.swift#L8))

### [IoTByJove/Core/Properties/ScaledTransformer.swift](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift)

- `public struct ScaledTransformer<Encoded: FixedWidthInteger>: ValueTransforming` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L4))
- `public typealias Published = Double` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L5))
- `public let magnitude: Encoded` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L6))
- `public init(_ magnitude: Encoded)` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L8))
- `public func encode(_ value: Double) -> Encoded` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L17))
- `public func decode(_ value: Encoded, previous: Double?) -> Double?` ([source](../Sources/IoTByJove/Core/Properties/ScaledTransformer.swift#L26))

### [IoTByJove/Core/Properties/ValueTransforming.swift](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift)

- `public protocol ValueTransforming` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L2))
- `associatedtype Published: Equatable` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L3))
- `associatedtype Encoded: Equatable` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L4))
- `func encode(_ value: Published) -> Encoded` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L6))
- `func decode(_ value: Encoded, previous: Published?) -> Published?` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L7))
- `public extension ValueTransforming` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L10))
- `func decode(_ value: Encoded) -> Published?` ([source](../Sources/IoTByJove/Core/Properties/ValueTransforming.swift#L11))

### [IoTByJove/Core/Serialization/CountedBytes.swift](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift)

- `public struct CountedBytes: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L12))
- `public let id: Data` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L13))
- `public init(from decoder: Decoder) throws` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L19))
- `public var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L23))
- `public init()` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L25))
- `public init(_ data: Data) throws` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L29))
- `public init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L36))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L45))
- `public var description: String` ([source](../Sources/IoTByJove/Core/Serialization/CountedBytes.swift#L50))

### [IoTByJove/Core/Serialization/IoTSerializable.swift](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift)

- `public enum IoTSerializeError: Error, Equatable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L11))
- `public protocol IoTPackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L16))
- `func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L17))
- `var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L18))
- `public extension IoTPackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L21))
- `func pack() -> Data` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L22))
- `public protocol IoTUnpackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L29))
- `init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L30))
- `public extension IoTUnpackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L33))
- `init(unpack data: Data) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L34))
- `public typealias IoTSerializable = IoTPackable & IoTUnpackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L40))
- `public extension FixedWidthInteger` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L52))
- `var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L53))
- `static var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L55))
- `init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L57))
- `func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L71))
- `public var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L80))
- `public static var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L81))
- `public init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L83))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L87))
- `public init()` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L93))
- `public var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L97))
- `public static var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L98))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L100))
- `public init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L104))
- `public extension IoTUnpackable where Self: RawRepresentable, Self.RawValue: IoTUnpackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L118))
- `init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L119))
- `public extension IoTPackable where Self: RawRepresentable, Self.RawValue: IoTPackable` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L128))
- `var packedSize: Int` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L129))
- `func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Core/Serialization/IoTSerializable.swift#L131))

### [IoTByJove/Devices/RFID/RFIDDetection.swift](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift)

- `public struct RFIDDetection: Equatable, Hashable, Codable, IoTSerializable, CustomStringConvertible, Sendable` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L4))
- `public let reader: UInt32` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L5))
- `public let timestampMS: UInt32` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L6))
- `public let id: Data` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L7))
- `public var packedSize: Int` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L9))
- `public var description: String` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L13))
- `public init()` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L17))
- `public init(reader: UInt32, timeStampMS: UInt32 = 0, id: Data)` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L23))
- `public init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L29))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTByJove/Devices/RFID/RFIDDetection.swift#L35))

### [IoTByJove/Devices/RFID/SampledRFIDDetection.swift](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift)

- `public struct SampledRFIDDetection: Equatable, Hashable, Codable, CustomStringConvertible, Sendable` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L10))
- `public let date: Date` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L11))
- `public let count: Int` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L12))
- `public let anotherRound: Bool` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L13))
- `public let rfid: RFIDDetection` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L14))
- `public init(date: Date = Date(), count: Int = 1, anotherRound: Bool = true, rfid: RFIDDetection)` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L16))
- `public var description: String` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L28))
- `public protocol RFIDProducing: AnyObject` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L34))
- `var currentRFID: SampledRFIDDetection?` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L35))
- `func resetRFID()` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L36))
- `public protocol RFIDConsumer: AnyObject` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L40))
- `func consumeRFID(_ detection: SampledRFIDDetection)` ([source](../Sources/IoTByJove/Devices/RFID/SampledRFIDDetection.swift#L41))

### [IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift)

- `public enum BLEValueFailure: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L10))
- `public enum BLEInitialRead: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L16))
- `public enum BLENotificationState: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L21))
- `public enum Failure: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L22))
- `public enum BLEWriteMode: Hashable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L38))
- `public enum BLEReadRequestResult: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L44))
- `public enum BLEWriteError: Error, Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L52))
- `public enum BLEWriteResult: Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L56))
- `public enum NotSentReason: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L57))
- `public protocol BLECharacteristicAccess: AnyObject` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L77))
- `func send(data: Data, to value: DeviceAddress, mode: BLEWriteMode, confirmed: (@MainActor (BLEWriteResult) -> Void)?)` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L79))
- `func request(value: DeviceAddress) -> BLEReadRequestResult` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L86))
- `func cachedValue(for value: DeviceAddress) -> Data?` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L87))
- `func sink(id: UUID, to characteristic: DeviceAddress, with: @escaping @MainActor (Data) -> Void) -> DeviceSubscription` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L88))
- `public extension BLECharacteristicAccess` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L91))
- `func send(data: Data, to value: DeviceAddress, confirmed: (@MainActor (BLEWriteResult) -> Void)? = nil)` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L92))
- `func send(data: Data, to value: DeviceAddress, mode: BLEWriteMode)` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L100))
- `public final class NullBLECharacteristicAccess: BLECharacteristicAccess` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L110))
- `public init()` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L111))
- `public func send(data: Data, to value: DeviceAddress, mode: BLEWriteMode, confirmed: (@MainActor (BLEWriteResult) -> Void)?)` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L113))
- `public func request(value: DeviceAddress) -> BLEReadRequestResult` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L122))
- `public func cachedValue(for value: DeviceAddress) -> Data?` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L123))
- `public func sink(id: UUID, to characteristic: DeviceAddress, with: @escaping @MainActor (Data) -> Void) -> DeviceSubscription` ([source](../Sources/IoTByJove/Transports/BLE/Communication/BLECharacteristicAccess.swift#L124))

### [IoTByJove/Transports/BLE/Connection/BLEDevice.swift](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift)

- `public class BLEDevice: NSObject, DeviceIdentifiable, BLECharacteristicAccess` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L14))
- `public private(set) var connectionState: ConnectionState = .disconnected()` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L35))
- `public private(set) var advertisedName: String?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L36))
- `public private(set) var peripheralName: String?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L37))
- `public private(set) var reportedName: String?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L38))
- `public var name: String` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L43))
- `public let service: BLEServiceIdentity` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L65))
- `public nonisolated let id: UUID` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L66))
- `public init(name: String?, deviceID: UUID, service: BLEServiceIdentity, makeConnection: @escaping @MainActor (Bool) -> Void)` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L69))
- `public convenience init(preview: String)` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L82))
- `public func connect()` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L91))
- `public func disconnect()` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L106))
- `public func send(data: Data, to value: DeviceAddress, mode: BLEWriteMode, confirmed: (@MainActor (BLEWriteResult) -> Void)?)` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L117))
- `public func send(data: Data, to identity: BLECharacteristicIdentity, mode: BLEWriteMode = .withoutResponse, confirmed: (@MainActor (BLEWriteResult) -> Void)? = nil)` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L126))
- `public func valueFailure(for address: DeviceAddress) -> BLEValueFailure?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L151))
- `public func valueFailure(for identity: BLECharacteristicIdentity) -> BLEValueFailure?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L155))
- `public func cachedValue(for value: DeviceAddress) -> Data?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L160))
- `public func cachedValue(for value: BLECharacteristicIdentity) -> Data?` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L164))
- `public func request(value: DeviceAddress) -> BLEReadRequestResult` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L170))
- `public func request(value: BLECharacteristicIdentity) -> BLEReadRequestResult` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L175))
- `public func notificationState(for address: DeviceAddress) -> BLENotificationState` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L185))
- `public func notificationState(for identity: BLECharacteristicIdentity) -> BLENotificationState` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L189))
- `public func sink(id: UUID, to characteristic: DeviceAddress, with receive: @escaping @MainActor (Data) -> Void) -> DeviceSubscription` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L194))
- `public func sink(id: UUID, to characteristic: DeviceAddress, initialRead: BLEInitialRead, with receive: @escaping @MainActor (Data) -> Void) -> DeviceSubscription` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L202))
- `public func sink(id: UUID, to characteristic: BLECharacteristicIdentity, initialRead: BLEInitialRead = .ifEmpty, with receive: @escaping @MainActor (Data) -> Void) -> DeviceSubscription` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L211))
- `public func updatePreviewConnection(_ state: ConnectionState)` ([source](../Sources/IoTByJove/Transports/BLE/Connection/BLEDevice.swift#L234))

### [IoTByJove/Transports/BLE/Discovery/BLEClient.swift](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift)

- `public final class BLEClient: DeviceScanner` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L13))
- `public private(set) var radioState: BLERadioState = .initializing` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L18))
- `public private(set) var devices: [BLEDevice] = []` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L19))
- `public convenience init(services: [BLEServiceIdentity])` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L21))
- `public var scanning = false` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L69))
- `public func removeDevice(_ device: BLEDevice)` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEClient.swift#L75))

### [IoTByJove/Transports/BLE/Discovery/BLEScanner.swift](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift)

- `public enum BLERadioState: Equatable, Sendable, SBJNomenclatureProviding, SBJTextPresentable` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift#L4))
- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift#L25))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift#L26))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift#L38))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Transports/BLE/Discovery/BLEScanner.swift#L39))

### [IoTByJove/Transports/BLE/Identity/BLECharacteristicIdentity.swift](../Sources/IoTByJove/Transports/BLE/Identity/BLECharacteristicIdentity.swift)

- `public struct BLECharacteristicIdentity: Hashable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLECharacteristicIdentity.swift#L30))
- `public var serviceIdentifier: CBUUID` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLECharacteristicIdentity.swift#L39))
- `public var identifier: CBUUID` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLECharacteristicIdentity.swift#L40))

### [IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift)

- `public struct BLEServiceIdentity: CustomStringConvertible, Hashable` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L5))
- `public let baseAddress: DeviceAddress` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L6))
- `public let name: String` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L7))
- `public let identifier: CBUUID` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L8))
- `public init(name: String)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L11))
- `public init(baseAddress: DeviceAddress, name: String)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L15))
- `public init(baseAddress: DeviceAddress, identifier: Data, name: String)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L20))
- `public init(identifier: CBUUID, name: String)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L34))
- `public init?(identifier: String, name: String)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L41))
- `public var description: String` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L46))
- `public static func == (lhs: Self, rhs: Self) -> Bool` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L48))
- `public func hash(into hasher: inout Hasher)` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L52))
- `public func characteristic(for address: DeviceAddress) -> BLECharacteristicIdentity` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L60))
- `public func characteristic(identifier: CBUUID) -> BLECharacteristicIdentity` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L65))
- `public func characteristic(identifier: String) -> BLECharacteristicIdentity?` ([source](../Sources/IoTByJove/Transports/BLE/Identity/BLEServiceIdentity.swift#L69))

### [IoTByJove/Transports/BLE/Properties/BLEProperty.swift](../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift)

- `public class BLEProperty<T: ValueTransforming>: TransformedProperty<T>` ([source](../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift#L11))
- `public init(broadcaster: any BLECharacteristicAccess, controlChar: DeviceAddress, feedbackChar: DeviceAddress, transformer: T, defaultValue: Published)` ([source](../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift#L15))
- `public convenience init(broadcaster: any BLECharacteristicAccess, characteristic: DeviceAddress, transformer: T, defaultValue: Published)` ([source](../Sources/IoTByJove/Transports/BLE/Properties/BLEProperty.swift#L42))

### [IoTByJove/Transports/BLE/Properties/DeviceProperty.swift](../Sources/IoTByJove/Transports/BLE/Properties/DeviceProperty.swift)

- `public macro DeviceProperty() = #externalMacro(module: "IoTByJovePlugin", type: "DevicePropertyMacro")` ([source](../Sources/IoTByJove/Transports/BLE/Properties/DeviceProperty.swift#L4))

### [IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift)

- `public final class BLERFIDProducer: RFIDProducing` ([source](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift#L16))
- `public private(set) var currentRFID: SampledRFIDDetection?` ([source](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift#L25))
- `public init(device: any BLECharacteristicAccess, component: DeviceComponent = EmptyComponent(), category: DeviceCategory = EmptyCategory(), subCategory: DeviceSubcategory = EmptySubCategory(), noiseThresholdMS: Int = 3000, silenceThresholdSecs: TimeInterval = 180.0)` ([source](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift#L27))
- `public func receive(_ detection: RFIDDetection)` ([source](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift#L60))
- `public func resetRFID()` ([source](../Sources/IoTByJove/Transports/BLE/RFID/BLERFIDProducer.swift#L101))

### [IoTByJove/Transports/BLE/UART/BLEUART.swift](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift)

- `public final class BLEUART` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L7))
- `public init(_ controlChar: DeviceAddress, _ feedbackChar: DeviceAddress, _ broadcaster: any BLECharacteristicAccess)` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L18))
- `public func connect()` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L40))
- `public func disconnect()` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L86))
- `public func call<T>(_ data: Data?, timeout: Int = 100, dropKey: String? = nil, _ parse: @escaping (Data) -> T?) async -> T?` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L99))
- `public func exchange(_ data: Data?, timeout: Int = 100, dropKey: String? = nil, expectation: BLEUARTExpectation = .feedback) async -> BLEUARTOutcome` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L110))
- `public func call(_ data: Data?, timeout: Int = 100, dropKey: String? = nil, response: (@MainActor (Data?) -> Void)? = nil)` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L137))
- `public func submit(_ data: Data?, timeout: Int = 100, dropKey: String? = nil, expectation: BLEUARTExpectation = .feedback, completion: (@MainActor (BLEUARTOutcome) -> Void)? = nil)` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUART.swift#L149))

### [IoTByJove/Transports/BLE/UART/BLEUARTLane.swift](../Sources/IoTByJove/Transports/BLE/UART/BLEUARTLane.swift)

- `public enum BLEUARTExpectation: Sendable` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUARTLane.swift#L11))
- `public enum BLEUARTFailure: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUARTLane.swift#L17))
- `public enum BLEUARTOutcome: Equatable, Sendable` ([source](../Sources/IoTByJove/Transports/BLE/UART/BLEUARTLane.swift#L24))

### [IoTByJove/Transports/Bonjour/MDNSClient.swift](../Sources/IoTByJove/Transports/Bonjour/MDNSClient.swift)

- `public final class MDNSClient: DeviceScanner` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSClient.swift#L12))
- `public private(set) var devices: [MDNSDevice] = []` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSClient.swift#L19))
- `public init(services: [String])` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSClient.swift#L21))
- `public var scanning` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSClient.swift#L25))

### [IoTByJove/Transports/Bonjour/MDNSDevice.swift](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift)

- `public final class MDNSDevice: DeviceIdentifiable` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L7))
- `public let service: String` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L8))
- `public nonisolated let id: UUID` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L9))
- `public let endpoint: NWEndpoint` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L10))
- `public var name: String` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L12))
- `public var advertisedData: String` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L13))
- `public init(service: String, endpoint: NWEndpoint, name: String)` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L15))
- `public convenience init(preview: String)` ([source](../Sources/IoTByJove/Transports/Bonjour/MDNSDevice.swift#L22))

### [IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift)

- `public final class HTTPRequestThrottler: Sendable` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L13))
- `public enum RequestResult: @unchecked Sendable` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L14))
- `public typealias Loader = @Sendable (URLRequest) async throws -> Data` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L20))
- `public typealias Completion = @Sendable (RequestResult) -> Void` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L21))
- `public init(minimumInterval: Duration = .seconds(1), loader: @escaping Loader = …)` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L63))
- `public func sendRequest(url: URL, completion: Completion? = nil)` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L73))
- `public func sendRequest(request: URLRequest, completion: Completion? = nil)` ([source](../Sources/IoTByJove/Transports/HTTP/HTTPRequestThrottler.swift#L77))

## IoTVendors

### [IoTVendors/CircuitCube/CircuitCube.swift](../Sources/IoTVendors/CircuitCube/CircuitCube.swift)

- `public final class CircuitCube` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L13))
- `public static let Service` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L22))
- `public var id: UUID` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L36))
- `public init(device: BLEDevice)` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L38))
- `public func connect()` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L47))
- `public func disconnect()` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L52))
- `public enum PowerDelivery: Sendable` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L58))
- `public var powerDelivery: PowerDelivery = .paced` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L63))
- `public func battery() async -> Double?` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L73))
- `public nonisolated static func isValidName(_ name: String) -> Bool` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L80))
- `public func name() async -> String` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L107))
- `public enum RenameResult: Equatable, Sendable` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L113))
- `public func name(set name: String = "") async -> Bool` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L121))
- `public func rename(_ name: String) async -> RenameResult` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L125))
- `public enum Port: String, Sendable` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L154))
- `public func power(set value: Int16, on port: Port, dropKey: String? = nil) async` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L160))
- `public func power(set value: Int16, on ports: [Port], dropKey: String? = nil) async` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L164))
- `public func power(set values: [Port: Int16], dropKey: String? = nil) async` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L171))
- `public func requestPower(_ values: [Port: Int16], dropKey: String? = nil)` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L177))
- `public func allOff() async -> Bool` ([source](../Sources/IoTVendors/CircuitCube/CircuitCube.swift#L190))

### [IoTVendors/PowerFunctions/PFBLETransmitter.swift](../Sources/IoTVendors/PowerFunctions/PFBLETransmitter.swift)

- `public struct PFBLETransmitter: PFTransmitter` ([source](../Sources/IoTVendors/PowerFunctions/PFBLETransmitter.swift#L5))
- `public init(device: BLEDevice, component: DeviceComponent = EmptyComponent(), category: DeviceCategory = EmptyCategory(), subCategory: DeviceSubcategory = EmptySubCategory())` ([source](../Sources/IoTVendors/PowerFunctions/PFBLETransmitter.swift#L14))
- `public func transmit(cmd: PFCommand)` ([source](../Sources/IoTVendors/PowerFunctions/PFBLETransmitter.swift#L28))
- `public var pfConnectionState: ConnectionState` ([source](../Sources/IoTVendors/PowerFunctions/PFBLETransmitter.swift#L32))

### [IoTVendors/PowerFunctions/PFClient.swift](../Sources/IoTVendors/PowerFunctions/PFClient.swift)

- `public final class PFClient<M: PFMeta>: DeviceScanner, RFIDConsumer` ([source](../Sources/IoTVendors/PowerFunctions/PFClient.swift#L8))
- `public private(set) var devices: [PFDevice<M>] = []` ([source](../Sources/IoTVendors/PowerFunctions/PFClient.swift#L13))
- `public var scanning` ([source](../Sources/IoTVendors/PowerFunctions/PFClient.swift#L14))
- `public init(transmitter: any PFTransmitter, meta: @escaping (SampledRFIDDetection) -> M?)` ([source](../Sources/IoTVendors/PowerFunctions/PFClient.swift#L16))
- `public func consumeRFID(_ detection: SampledRFIDDetection)` ([source](../Sources/IoTVendors/PowerFunctions/PFClient.swift#L32))

### [IoTVendors/PowerFunctions/PFCommand.swift](../Sources/IoTVendors/PowerFunctions/PFCommand.swift)

- `public enum PFPort: UInt8, CaseIterable, Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L4))
- `public init()` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L8))
- `public var description: String` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L10))
- `public enum PFMode: UInt8, CaseIterable, Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L18))
- `public init()` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L23))
- `public var description: String` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L25))
- `public struct PFCommand: Hashable, Equatable, Codable, IoTSerializable, CustomStringConvertible, Sendable` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L33))
- `public let channel: UInt8 // 1...4` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L34))
- `public let port: PFPort` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L35))
- `public let power: Int8` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L36))
- `public let mode: PFMode` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L37))
- `public var packedSize: Int` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L39))
- `public init()` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L41))
- `public var description: String` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L48))
- `public init(channel: UInt8 = 1, port: PFPort = .A, power: Int8 = 0, mode: PFMode = .combo)` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L52))
- `public init(unpack data: Data, _ cursor: inout Int) throws` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L59))
- `public func pack(into data: inout Data)` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L66))
- `public protocol PFTransmitter` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L75))
- `func transmit(cmd: PFCommand)` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L76))
- `var pfConnectionState: ConnectionState` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L77))
- `public protocol PFDeviceTransmitter` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L81))
- `func transmit(port: PFPort, power: Int8)` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L82))
- `var pfConnectionState: ConnectionState` ([source](../Sources/IoTVendors/PowerFunctions/PFCommand.swift#L83))

### [IoTVendors/PowerFunctions/PFDevice.swift](../Sources/IoTVendors/PowerFunctions/PFDevice.swift)

- `public final class PFDevice<M: PFMeta>: DeviceIdentifiable, PFDeviceTransmitter` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L8))
- `public nonisolated let id: UUID` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L9))
- `public let info: M` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L10))
- `public init(info: M, transmitter: any PFTransmitter)` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L14))
- `public var pfConnectionState: ConnectionState` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L21))
- `public func ping()` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L23))
- `public func hasTimedOut(referenceDate: Date) -> Bool` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L27))
- `public func transmit(port: PFPort, power: Int8)` ([source](../Sources/IoTVendors/PowerFunctions/PFDevice.swift#L32))

### [IoTVendors/PowerFunctions/PFMeta.swift](../Sources/IoTVendors/PowerFunctions/PFMeta.swift)

- `public protocol PFMeta` ([source](../Sources/IoTVendors/PowerFunctions/PFMeta.swift#L4))
- `var id: Data` ([source](../Sources/IoTVendors/PowerFunctions/PFMeta.swift#L5))
- `var channel: UInt8` ([source](../Sources/IoTVendors/PowerFunctions/PFMeta.swift#L6))
- `var mode: PFMode` ([source](../Sources/IoTVendors/PowerFunctions/PFMeta.swift#L7))
- `var timeout: TimeInterval` ([source](../Sources/IoTVendors/PowerFunctions/PFMeta.swift#L8))

### [IoTVendors/CircuitCube/CircuitCubeNomenclature.swift](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift)

- `public enum CircuitCubeNomenclature: SBJNomenclatureSet` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L3))
- `public static let all: [String: SBJNomenclature]` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L4))

**extension CircuitCube: SBJNomenclatureProviding**

- `public nonisolated static var nomenclature: SBJNomenclature` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L20))

**extension CircuitCube.Port: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L24))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L26))
- `public var presentedValue: String` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L34))
- `public var accessibilityValue: String?` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L35))
- `public var abbreviation: String` ([source](../Sources/IoTVendors/CircuitCube/CircuitCubeNomenclature.swift#L36))

### [IoTByJove/Transports/BLE/BLEPresentation.swift](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift)


**extension BLEServiceIdentity: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L4))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L5))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L6))

**extension BLEWriteResult: SBJNomenclatureProviding, SBJTextPresentable**

- `public static var nomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L10))
- `public var valueNomenclature: SBJNomenclature` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L12))
- `public var presentedValue: String` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L21))
- `public var accessibilityValue: String?` ([source](../Sources/IoTByJove/Transports/BLE/BLEPresentation.swift#L22))
