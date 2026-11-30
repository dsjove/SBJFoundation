import Foundation

public extension NumberFormatter {
    /// A fresh locale-aware decimal formatter for editable numeric text.
    static func sbjEditing(locale: Locale, integral: Bool = false) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        if integral { formatter.maximumFractionDigits = 0 }
        formatter.generatesDecimalNumbers = true
        return formatter
    }

    func sbjDecimal(from text: String) -> Decimal? {
        number(from: text)?.decimalValue
    }

    func sbjString(from value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value)
        return string(from: number) ?? number.stringValue
    }

    func sbjInteger<Value: FixedWidthInteger & LosslessStringConvertible>(from text: String, as type: Value.Type = Value.self) -> Value? {
        guard let number = number(from: text) else { return nil }
        return Value(number.stringValue)
    }

    func sbjString<Value: FixedWidthInteger & LosslessStringConvertible>(from value: Value) -> String {
        guard let number = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX"))
            .map(NSDecimalNumber.init(decimal:)) else { return String(value) }
        return string(from: number) ?? String(value)
    }
}
