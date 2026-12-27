import Foundation
import SBJStructure
import SBJLocalization

public extension SBJSchemaValue {
	/// Explicit structural adapters, never Mirror or arbitrary serialization.
	/// Unsupported leaf values are not replaced by invented textual values.
	static func read(_ value: Any, options: SBJTraversalOptions) -> Self? {
		var budget = SBJRuntimeEvidenceBudget(nodes: 10_000, bytes: Int.max)
		return try? readBounded(value, options: options, budget: &budget)
	}

	static func readBounded(
		_ value: Any,
		options: SBJTraversalOptions,
		budget: inout SBJRuntimeEvidenceBudget
	) throws -> Self? {
		let result = read(value, options: options.subtracting(.semanticPossession), depth: 0, budget: &budget)
		guard !budget.exhausted else { throw SBJSemanticValueError.resourceLimit }
		return result
	}

	private static func read(
		_ value: Any,
		options: SBJTraversalOptions,
		depth: Int,
		budget: inout SBJRuntimeEvidenceBudget
	) -> Self? {
		guard depth <= 64 else { budget.exhausted = true; return nil }
		guard budget.consume(nodes: 1, bytes: 0) else { return nil }
		let type = Swift.type(of: value)
		// Optional casts can implicitly unwrap. Inspect the container first.
		if case .optional? = SBJStructuralType.container(of: type) {
			guard let container = value as? any SBJStructuralValueContainer else { return nil }
			guard let child = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).first else { return .null }
			return read(child.value, options: options, depth: depth + 1, budget: &budget)
		}
		if type == String.self, let value = value as? String { return budget.consume(nodes: 0, bytes: value.utf8.count) ? .text(value) : nil }
		if type == Bool.self, let value = value as? Bool { return .bool(value) }
		if type == Decimal.self, let value = value as? Decimal { return value.isNaN ? nil : .decimal(value) }
		if let value = value as? any FixedWidthInteger { return integer(value) }
		if let value = value as? any BinaryFloatingPoint {
			let number = Double(value)
			return number.isFinite ? .number(number) : nil
		}
		if type == Date.self, let value = value as? Date, value.timeIntervalSince1970.isFinite {
			return .date(value)
		}
		if type == UUID.self, let value = value as? UUID { return .text(value.uuidString) }
		if type == URL.self, let value = value as? URL { return budget.consume(nodes: 0, bytes: value.absoluteString.utf8.count) ? .url(value) : nil }
		if type == Data.self, let value = value as? Data { return budget.consume(nodes: 0, bytes: value.count) ? .data(value) : nil }
		if type == FontFamily.self, let value = value as? FontFamily { return budget.consume(nodes: 0, bytes: value.name.utf8.count) ? .text(value.name) : nil }
		if type == SBJReferencedContentID.self, let value = value as? SBJReferencedContentID { return budget.consume(nodes: 0, bytes: value.rawValue.utf8.count) ? .text(value.rawValue) : nil }
		if type == CodableColor.self, let value = value as? CodableColor {
			guard [value.red, value.green, value.blue, value.opacity].allSatisfy(\.isFinite) else { return nil }
			return .object(["red": .number(value.red), "green": .number(value.green), "blue": .number(value.blue), "opacity": .number(value.opacity)])
		}
		if let value = value as? any SBJSchemaMeasurement { return value.schemaMeasurement }
		if let unit = value as? any UnitType { return .text(unit.symbol) }
		if let associated = value as? any SBJStructuredEnum {
			var payload: [String: Self] = [:]
			for child in associated.sbjActiveAssociatedChildren() {
				guard budget.consume(nodes: 0, bytes: child.title.utf8.count), payload[child.title] == nil,
					  let value = read(child.value, options: options, depth: depth + 1, budget: &budget) else { return nil }
				payload[child.title] = value
			}
			return .enumeration(caseName: associated.sbjCaseName, payload: payload)
		}
		if let named = value as? any SBJEnumCaseIdentifiable { return .enumeration(caseName: named.sbjCaseName, payload: [:]) }
		if let structure = value as? any SBJStructured {
			return object(structure, options: options, depth: depth, budget: &budget)
		}
		if let container = value as? any SBJStructuralValueContainer {
			let children = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil)
			if case .dictionary? = SBJStructuralType.container(of: type) {
				var entries: [Entry] = []
				for child in children {
					guard let rawKey = child.dictionaryKey,
						  let key = read(rawKey, options: options, depth: depth + 1, budget: &budget),
						  let value = read(child.value, options: options, depth: depth + 1, budget: &budget) else { return nil }
					entries.append(.init(key: key, value: value))
				}
				return .dictionary(entries)
			}
			var elements: [Self] = []
			for child in children {
				guard let element = read(child.value, options: options, depth: depth + 1, budget: &budget) else { return nil }
				elements.append(element)
			}
			return .array(elements)
		}
		if (value is any SBJStructuralScalar || value is any CaseIterable), let raw = value as? any RawRepresentable {
			let rawValue = raw.rawValue
			if Swift.type(of: rawValue) != type,
			   rawValue is String || rawValue is any FixedWidthInteger || rawValue is any BinaryFloatingPoint {
				return read(rawValue, options: options, depth: depth + 1, budget: &budget)
			}
		}
		return nil
	}

	private static func integer<Value: FixedWidthInteger>(_ value: Value) -> Self? {
		Value.isSigned ? Int64(exactly: value).map(Self.signed) : UInt64(exactly: value).map(Self.unsigned)
	}

	private static func object<Value: SBJStructured>(
		_ value: Value,
		options: SBJTraversalOptions,
		depth: Int,
		budget: inout SBJRuntimeEvidenceBudget
	) -> Self? {
		var properties: [String: Self] = [:]
		for property in SBJStructuralTraversal.definition(of: Value.self, options: options) {
			guard budget.consume(nodes: 0, bytes: property.sourceName.utf8.count), properties[property.sourceName] == nil,
				  let child = read(property.metadata.value(in: value), options: options,
								   depth: depth + 1, budget: &budget) else { return nil }
			properties[property.sourceName] = child
		}
		return .object(properties)
	}

	/// Interpret the supplied operand using the actual declared destination.
	/// Structure owns construction through public Swift protocols. Semantic
	/// containers, case identity and named structural fields retain their
	/// existing meaning; none of these operations authorizes assignment.
	func swiftOperand(as type: Any.Type) -> Any? {
		if let container = type as? any SBJSchemaOperandContainer.Type { return container.operand(from: self) }
		if let enumeration = type as? any CaseIterable.Type { return enumOperand(enumeration) }
		if case .object = self, let structure = type as? any SBJMutableStructure.Type {
			return structuredOperand(structure)
		}
		// Text is an exact literal, not a type inference or an expression.
		// A failed public literal initializer is not a reason to try another
		// interpretation of the same text.
		if case .text(let literal) = self {
			if type is any LosslessStringConvertible.Type {
				return try? SBJRuntimeConstruction.constructValue(type, fromLiteral: literal)
			}
			if type is any Numeric.Type {
				// Numeric Codable destinations without a lossless String
				// initializer receive the exact numeric token, not a Double
				// intermediate or a JSON string. The decoder owns syntax,
				// precision and destination-specific representability.
				guard !literal.isEmpty, literal.utf8.allSatisfy({ byte in
					switch byte {
					case 43, 45, 46, 48...57, 69, 101: true
					default: false
					}
				}) else { return nil }
				return try? SBJRuntimeConstruction.constructValue(type, fromJSON: Data(literal.utf8))
			}
			return scalarOperand(literal, as: type)
		}
		// Preserve the existing exact integral and finite floating-point rules
		// independently of the destination's concrete numerical type.
		if let integer = type as? any FixedWidthInteger.Type { return integerOperand(integer) }
		if let floating = type as? any BinaryFloatingPoint.Type { return floatingOperand(floating) }
		switch self {
		case .bool(let value): return scalarOperand(value, as: type)
		case .signed(let value): return scalarOperand(value, as: type)
		case .unsigned(let value): return scalarOperand(value, as: type)
		case .number(let value) where value.isFinite: return scalarOperand(value, as: type)
		case .decimal(let value) where !value.isNaN: return scalarOperand(value, as: type)
		// These are already typed semantic values, not alternative scalar
		// spellings. Preserve their identity without recoding their storage.
		case .date(let value) where value.timeIntervalSince1970.isFinite: return exactOperand(value, as: type)
		case .url(let value): return exactOperand(value, as: type)
		case .data(let value): return exactOperand(value, as: type)
		default: return nil
		}
	}

	private func exactOperand<Value>(_ value: Value, as type: Any.Type) -> Any? {
		type == Value.self ? value as Any : nil
	}

	private func scalarOperand<Value: Encodable>(_ value: Value, as type: Any.Type) -> Any? {
		if let exact = exactOperand(value, as: type) { return exact }
		// Use the destination's Codable contract for a complete scalar.
		// This is an internal protocol bridge, not a model-generated JSON
		// representation or an inferred encoding of arbitrary source objects.
		guard type is any Decodable.Type,
			  let encoded = try? JSONEncoder().encode(value) else { return nil }
		return try? SBJRuntimeConstruction.constructValue(type, fromJSON: encoded)
	}

	private func structuredOperand<Value: SBJMutableStructure>(_ type: Value.Type) -> Any? {
		guard case .object(let fields) = self, !SBJStructuralType.isAtomic(type),
			  !(type is AnyObject.Type), var candidate = type.sbjDefaultValue() else { return nil }
		// Use the declared writable-property mechanism, never inferred key paths
		// or arbitrary Codable coercion. Omitted properties retain declared defaults.
		for name in fields.keys.sorted() {
			guard let input = fields[name],
				  let property = type.sbjProperties.enumerated().first(where: { $0.element.sourceName == name }),
				  property.element.storage == .stored, property.element.access == .readWrite,
				  let operand = input.swiftOperand(as: property.element.valueType),
				  let next = try? SBJStructuralMutation.replacing(candidate, at: ["field:\(property.offset)"][...], with: operand) else { return nil }
			candidate = next
		}
		do { try SBJInvariantCheck.validate(candidate, at: .root) } catch { return nil }
		return candidate
	}

	private func integerOperand<Value: FixedWidthInteger>(_ type: Value.Type) -> Any? {
		switch self {
		case .signed(let value): return Value(exactly: value)
		case .unsigned(let value): return Value(exactly: value)
		case .number(let value) where value.isFinite: return Value(exactly: value)
		default: return nil
		}
	}

	private func floatingOperand<Value: BinaryFloatingPoint>(_ type: Value.Type) -> Any? {
		let result: Value?
		switch self {
		case .signed(let value): result = Value(value)
		case .unsigned(let value): result = Value(value)
		case .number(let value) where value.isFinite: result = Value(value)
		default: result = nil
		}
		guard let result, result.isFinite else { return nil }
		return result
	}

	private func enumOperand<Value: CaseIterable>(_ type: Value.Type) -> Any? {
		let matches = Value.allCases.filter { candidate in
			if let named = candidate as? any SBJEnumCaseIdentifiable {
				switch self {
				case .enumeration(let name, let payload):
					return payload.isEmpty && name == named.sbjCaseName
				case .text(let literal):
					if literal == named.sbjCaseName { return true }
				default: break
				}
			}
			if let raw = candidate as? any RawRepresentable {
				return Self.read(raw.rawValue, options: .all) == self
			}
			return false
		}
		return matches.count == 1 ? matches.first : nil
	}
}

// The existential is necessary to extract the amount and unit from an
// arbitrary specialization of SBJStructure's generic UnitValue.
private protocol SBJSchemaMeasurement {
	var schemaMeasurement: SBJSchemaValue? { get }
}

extension UnitValue: SBJSchemaMeasurement {
	fileprivate var schemaMeasurement: SBJSchemaValue? {
		guard value.isFinite else { return nil }
		guard let amount = Decimal(string: String(value), locale: Locale(identifier: "en_US_POSIX")), !amount.isNaN else { return nil }
		return .measurement(amount: amount, unit: unit.symbol)
	}
}

// Swift's erased metatype cannot construct a typed generic container. These
// private conformances open only the supported actual container types.
private protocol SBJSchemaOperandContainer {
	static func operand(from value: SBJSchemaValue) -> Any?
}

extension Optional: SBJSchemaOperandContainer {
	fileprivate static func operand(from value: SBJSchemaValue) -> Any? {
		if case .null = value { return Self.none as Any }
		guard let wrapped = value.swiftOperand(as: Wrapped.self) as? Wrapped else { return nil }
		return Self.some(wrapped) as Any
	}
}

extension Array: SBJSchemaOperandContainer {
	fileprivate static func operand(from value: SBJSchemaValue) -> Any? {
		guard case .array(let values) = value else { return nil }
		var result: Self = []
		for value in values {
			guard let element = value.swiftOperand(as: Element.self) as? Element else { return nil }
			result.append(element)
		}
		return result
	}
}

extension Set: SBJSchemaOperandContainer {
	fileprivate static func operand(from value: SBJSchemaValue) -> Any? {
		guard case .array(let values) = value else { return nil }
		var result: Self = []
		for value in values {
			guard let element = value.swiftOperand(as: Element.self) as? Element, result.insert(element).inserted else { return nil }
		}
		return result
	}
}

extension Dictionary: SBJSchemaOperandContainer {
	fileprivate static func operand(from value: SBJSchemaValue) -> Any? {
		guard case .dictionary(let entries) = value else { return nil }
		var result: Self = [:]
		for entry in entries {
			guard let key = entry.key.swiftOperand(as: Key.self) as? Key,
				  let value = entry.value.swiftOperand(as: Value.self) as? Value,
				  result.index(forKey: key) == nil else { return nil }
			result.updateValue(value, forKey: key)
		}
		return result
	}
}
