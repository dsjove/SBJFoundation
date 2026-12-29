import Foundation
import SBJStructuredSemantics

extension SBJSchemaValue {
	/// Human-readable review text. Keep exact numbers and literal contents;
	/// this representation is not a tool operand or audit encoding.
	var reviewText: String {
		switch self {
		case .null: return String(localized: "Not set", bundle: .module)
		case .bool(let value): return String(value)
		case .signed(let value): return String(value)
		case .unsigned(let value): return String(value)
		case .number(let value): return String(value)
		case .decimal(let value): return NSDecimalNumber(decimal: value).stringValue
		case .text(let value): return "“" + value + "”"
		case .date(let value): return value.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
		case .url(let value): return value.absoluteString
		case .data(let value): return value.base64EncodedString()
		case .array(let values): return "[" + values.map(\.reviewText).joined(separator: ", ") + "]"
		case .object(let fields): return "{" + Self.reviewFields(fields) + "}"
		case .dictionary(let entries):
			return "[" + entries.map { $0.key.reviewText + ": " + $0.value.reviewText }.joined(separator: ", ") + "]"
		case .enumeration(let name, let payload):
			return payload.isEmpty ? name : name + " (" + Self.reviewFields(payload) + ")"
		case .measurement(let amount, let unit):
			let value = NSDecimalNumber(decimal: amount).stringValue
			return unit.isEmpty ? value : value + " " + unit
		}
	}

	private static func reviewFields(_ fields: [String: Self]) -> String {
		fields.sorted { $0.key < $1.key }.map { $0.key + ": " + $0.value.reviewText }.joined(separator: ", ")
	}
}
