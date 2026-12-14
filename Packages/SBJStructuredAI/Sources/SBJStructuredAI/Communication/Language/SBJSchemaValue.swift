import Foundation

/// Explicitly supported values, not arbitrary reflection or encoded Swift objects.
/// Preserve integer and decimal precision independently of floating point.
indirect enum SBJSchemaValue: Sendable, Equatable {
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

    struct Entry: Sendable, Equatable {
        let key: SBJSchemaValue
        let value: SBJSchemaValue
    }
}
