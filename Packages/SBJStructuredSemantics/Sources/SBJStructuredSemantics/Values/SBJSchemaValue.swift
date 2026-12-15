import Foundation

/// Explicitly supported values, not arbitrary reflection or encoded Swift objects.
/// Preserve integer and decimal precision independently of floating point.
public indirect enum SBJSchemaValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case signed(Int64)
    case unsigned(UInt64)
    case number(Double)
    case decimal(Decimal)
    case text(String)
    case date(Date)
    case url(URL)
    case data(Data)
    case array([Self])
    case object([String: Self])
    /// A dictionary whose keys need not be strings.
    case dictionary([Entry])
    case enumeration(caseName: String, payload: [String: Self])
    case measurement(amount: Decimal, unit: String)

    public struct Entry: Sendable, Equatable {
        public let key: SBJSchemaValue
        public let value: SBJSchemaValue

        public init(key: SBJSchemaValue, value: SBJSchemaValue) {
            self.key = key
            self.value = value
        }
    }
}

/// Runtime state of an otherwise valid structural address.
public enum SBJRuntimeState: String, Sendable, Equatable {
    case unset, inactive, missing, empty
}

/// Structural work exhaustion, independent of encoded size.
public enum SBJSemanticValueError: Error, Equatable, Sendable {
    case resourceLimit
}
