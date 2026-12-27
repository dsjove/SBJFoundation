import SBJStructuredSemantics
import Foundation
import SBJLocalization

private typealias N = SBJEncodingNode
private func s<T>(_ value: T) -> N { .string(String(describing: value)) }
private func strings(_ values: [String]) -> N { .list(values, N.string) }
private func encodeSymbol(_ symbol: SBJSymbol) -> N {
	// A bundle reference is declaration metadata, not a local filesystem path.
	switch symbol {
	case .system(let name): .tag("system", ["name": .string(name)])
	case .asset(let name, let bundle): .tag("asset", ["name": .string(name), "bundleIdentifier": .optional(bundle?.bundleIdentifier, N.string)])
	case .bundleImage(let name, let ext, let directory, let bundle): .tag("bundleImage", ["name": .string(name), "extension": .optional(ext, N.string), "subdirectory": .optional(directory, N.string), "bundleIdentifier": .optional(bundle?.bundleIdentifier, N.string)])
	}
}
func encodeNomenclature(_ value: SBJNomenclature) -> SBJEncodingNode {
	var fields: [String: N] = ["title": .string(value.title), "aliases": strings(value.aliases)]
	if let semanticType = value.semanticType { fields["semanticType"] = .string(semanticType) }
	if let summary = value.summary { fields["summary"] = .string(summary) }
	if let details = value.details { fields["details"] = .string(details) }
	if let symbol = value.symbol { fields["symbol"] = encodeSymbol(symbol) }
	if let label = value.accessibilityLabel { fields["accessibilityLabel"] = .string(label) }
	if let hint = value.accessibilityHint { fields["accessibilityHint"] = .string(hint) }
	if !value.children.isEmpty { fields["children"] = .object(value.children.mapValues(encodeNomenclature)) }
	return .object(fields)
}
extension SBJSchemaValue {
	var encodingNode: SBJEncodingNode {
		switch self {
		case .null: .tag("null", [:])
		case .bool(let v): .tag("bool", ["value": .boolean(v)])
		case .signed(let v): .tag("signed", ["value": .integer(v)])
		case .unsigned(let v): .tag("unsigned", ["value": .integer(v)])
		case .number(let v): .tag("number", ["value": v.isFinite ? .number(String(v)) : s(v)])
		case .decimal(let v): .tag("decimal", ["value": .string(NSDecimalNumber(decimal: v).stringValue)])
		case .text(let v): .tag("text", ["value": .string(v)])
		case .date(let v): .tag("date", ["secondsSince1970": v.timeIntervalSince1970.isFinite ? .number(String(v.timeIntervalSince1970)) : s(v.timeIntervalSince1970)])
		case .url(let v): .tag("url", ["value": .string(v.absoluteString)])
		case .data(let v): .tag("data", ["base64": .string(v.base64EncodedString())])
		case .array(let v): .tag("array", ["value": .array(v.map(\.encodingNode))])
		case .object(let v): .tag("object", ["value": .object(v.mapValues(\.encodingNode))])
		case .dictionary(let v): .tag("dictionary", ["entries": .list(v) { .object(["key": $0.key.encodingNode, "value": $0.value.encodingNode]) }])
		case .enumeration(let name, let payload): .tag("enumeration", ["case": .string(name), "payload": .object(payload.mapValues(\.encodingNode))])
		case .measurement(let amount, let unit): .tag("measurement", ["amount": .string(NSDecimalNumber(decimal: amount).stringValue), "unit": .string(unit)])
		}
	}
}

/// Typed read and receipt evidence, independent of the native argument schema.
/// Exact integral/decimal literals remain strings to avoid Double rounding.
extension SBJSchemaValue {
	var toolValueNode: SBJEncodingNode {
		func value(_ kind: String, _ content: N) -> N { .tag(kind, ["value": content]) }
		func fields(_ fields: [String: SBJSchemaValue]) -> N {
			.array(fields.keys.sorted().map { .object(["name": .string($0), "value": fields[$0]!.toolValueNode]) })
		}
		switch self {
		case .null: return value("null", .null)
		case .bool(let v): return value("bool", .boolean(v))
		case .signed(let v): return value("signed", .string(String(v)))
		case .unsigned(let v): return value("unsigned", .string(String(v)))
		case .number(let v): return value("number", v.isFinite ? .number(String(v)) : .string(String(v)))
		case .decimal(let v): return value("decimal", .string(NSDecimalNumber(decimal: v).stringValue))
		case .text(let v): return value("text", .string(v))
		case .date(let v): return value("date", v.timeIntervalSince1970.isFinite ? .number(String(v.timeIntervalSince1970)) : .string(String(v.timeIntervalSince1970)))
		case .url(let v): return value("url", .string(v.absoluteString))
		case .data(let v): return value("data", .string(v.base64EncodedString()))
		case .array(let v): return value("array", .array(v.map(\.toolValueNode)))
		case .object(let v): return value("object", fields(v))
		case .dictionary(let v): return value("dictionary", .array(v.map { .object(["key": $0.key.toolValueNode, "value": $0.value.toolValueNode]) }))
		case .enumeration(let name, let payload): return value("enumeration", .object(["caseName": .string(name), "payload": fields(payload)]))
		case .measurement(let amount, let unit): return value("measurement", .object(["amount": .string(NSDecimalNumber(decimal: amount).stringValue), "unit": .string(unit)]))
		}
	}
}
