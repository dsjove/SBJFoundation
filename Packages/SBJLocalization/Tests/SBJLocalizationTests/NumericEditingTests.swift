import Foundation
import Testing
@testable import SBJLocalization

struct NumericEditingTests {
    @Test func localeDecimalRoundTrip() {
        let formatter = NumberFormatter.sbjEditing(locale: Locale(identifier: "de_DE"))
        let value = Decimal(string: "12.5", locale: Locale(identifier: "en_US_POSIX"))!
        #expect(formatter.sbjDecimal(from: formatter.sbjString(from: value)) == value)
        #expect(formatter.sbjDecimal(from: "not a number") == nil)
    }

    @Test func fixedWidthParsingAndFormatting() {
        let formatter = NumberFormatter.sbjEditing(locale: Locale(identifier: "en_US"), integral: true)
        let value: Int16 = 1234
        #expect(formatter.sbjInteger(from: formatter.sbjString(from: value), as: Int16.self) == value)
        #expect(formatter.sbjInteger(from: "256", as: UInt8.self) == nil)
    }

    @Test func clamp() {
        #expect((-2.0).clamped(to: 0...1) == 0)
        #expect(0.5.clamped(to: 0...1) == 0.5)
        #expect(2.0.clamped(to: 0...1) == 1)
    }
}
