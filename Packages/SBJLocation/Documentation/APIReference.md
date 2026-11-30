# API reference

Source-linked declaration index derived from the checked-in Swift source, not a compiler symbol graph. Follow the links for complete signatures, availability, constraints and documentation comments. Conditional declarations may repeat; implicit protocol requirements, inherited members and macro-generated declarations are not exhaustively indexed.

## [SBJLocation/LocationProvider.swift](../Sources/SBJLocation/LocationProvider.swift)

- `public protocol LocationProvider: AnyObject` ([source](../Sources/SBJLocation/LocationProvider.swift#L6))
- `public enum LocationFactory` ([source](../Sources/SBJLocation/LocationProvider.swift#L27))
- `public static func make() -> any LocationProvider` ([source](../Sources/SBJLocation/LocationProvider.swift#L29))

## [SBJLocation/LocationValue.swift](../Sources/SBJLocation/LocationValue.swift)

- `public struct LocationValue: Codable, Equatable, HasContentCheckable` ([source](../Sources/SBJLocation/LocationValue.swift#L9))
- `public var latitude: CLLocationDegrees` ([source](../Sources/SBJLocation/LocationValue.swift#L10))
- `public var longitude: CLLocationDegrees` ([source](../Sources/SBJLocation/LocationValue.swift#L11))
- `public var altitude: CLLocationDistance` ([source](../Sources/SBJLocation/LocationValue.swift#L12))
- `public var horizontalAccuracy: CLLocationAccuracy` ([source](../Sources/SBJLocation/LocationValue.swift#L13))
- `public var verticalAccuracy: CLLocationAccuracy` ([source](../Sources/SBJLocation/LocationValue.swift#L14))
- `public var course: CLLocationDirection` ([source](../Sources/SBJLocation/LocationValue.swift#L15))
- `public var courseAccuracy: CLLocationDirectionAccuracy` ([source](../Sources/SBJLocation/LocationValue.swift#L16))
- `public var speed: CLLocationSpeed` ([source](../Sources/SBJLocation/LocationValue.swift#L17))
- `public var speedAccuracy: CLLocationSpeedAccuracy` ([source](../Sources/SBJLocation/LocationValue.swift#L18))
- `public var timestamp: Date` ([source](../Sources/SBJLocation/LocationValue.swift#L19))
- `public init(_ location: CLLocation)` ([source](../Sources/SBJLocation/LocationValue.swift#L21))
- `public var hasContent: Bool` ([source](../Sources/SBJLocation/LocationValue.swift#L37))
- `public var location: CLLocation` ([source](../Sources/SBJLocation/LocationValue.swift#L44))

