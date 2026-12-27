import Foundation

/// Destination-directed construction of Swift values. The actual metatype
/// determines the applicable public construction protocol. No source code is
/// generated or executed, and constructing a value does not admit a mutation.
/// Structured member construction is a separate operation with its own naming
/// and default-value contract.
public enum SBJRuntimeConstruction {
	public enum Failure: Error, Equatable {
		case expectedObject
		case unknownMember(String)
		case ambiguousMember(String)
		case duplicateMember(String)
		case invalidValue(String)
		case decodingFailed
		case notDecodable
		case notLosslesslyStringConvertible
		case invalidLiteral
		case nonfiniteValue
	}

	/// Construct a value from an exact literal using its public Swift contract.
	/// The destination alone determines interpretation. Do not trim, fold case,
	/// infer a type, interpret JSON, or execute a string expression.
	public static func constructValue(_ type: Any.Type, fromLiteral literal: String) throws -> Any {
		guard let convertible = type as? any LosslessStringConvertible.Type else {
			throw Failure.notLosslesslyStringConvertible
		}
		guard let value = convertible.init(literal) else { throw Failure.invalidLiteral }
		// Reject nonfinite numeric input through the public numeric capability,
		// independent of the concrete floating-point type.
		if let number = value as? any BinaryFloatingPoint, !number.isFinite {
			throw Failure.nonfiniteValue
		}
		return value
	}

	/// Construct the actual declared Decodable type from a caller-supplied decoder.
	/// This permits native typed input without a JSON round trip. The caller's
	/// decoder supplies the representation; the type supplies its interpretation.
	public static func constructValue(_ type: Any.Type, from decoder: any Decoder) throws -> Any {
		guard let decodable = type as? any Decodable.Type else { throw Failure.notDecodable }
		return try decodable.init(from: decoder) as Any
	}

	/// Decode one complete Codable value (including a scalar or explicit null)
	/// from existing JSON data. This does not perform structural name matching,
	/// supply defaults, apply property constraints or change the owner.
	public static func constructValue(
		_ type: Any.Type,
		fromJSON data: Data,
		using decoder: JSONDecoder = JSONDecoder()
	) throws -> Any {
		guard let decodable = type as? any Decodable.Type else { throw Failure.notDecodable }
		return try decoder.decode(decodable, from: data) as Any
	}

	/// Returns canonical Swift property names, rejecting unrecognized and ambiguous names.
	/// Renaming is performed before Decodable sees the input. A constructor parameter's
	/// external label is an alias for its actual stored member, never a separate field.
	private static func canonicalFields<T: SBJStructured>(
		_ supplied: [String: Any], for type: T.Type
	) throws -> [String: Any] {
		let members = type.sbjProperties.filter { $0.storage == .stored }
		let initializerMembers = type.sbjInitializerMembers
		var resolved: [String: Any] = [:]
		// TODO: Distinguish programmatic construction (literal member identity)
		// from semantic construction (nomenclature matching and ambiguity).
		// Do not give exact Swift names priority in both contexts without
		// establishing which contract the caller is using.
		for (name, value) in supplied {
			let matches = members.filter { property in
				let labels = [property.sourceName, property.displayName] +
					(property.info.map { [$0.title] + $0.aliases } ?? []) +
					initializerMembers.filter { $0.parameter.propertyName == property.sourceName }
						.flatMap { [$0.parameter.label].compactMap { $0 } }
				return labels.contains {
					!$0.isEmpty && $0.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
				}
			}
			guard !matches.isEmpty else { throw Failure.unknownMember(name) }
			guard matches.count == 1 else { throw Failure.ambiguousMember(name) }
			let canonical = matches[0].sourceName
			guard resolved[canonical] == nil else { throw Failure.duplicateMember(canonical) }
			resolved[canonical] = value
		}
		return resolved
	}

	private static func object(from data: Data) throws -> [String: Any] {
		let value = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
		guard let object = value as? [String: Any] else { throw Failure.expectedObject }
		return object
	}

	/// Construct a structured model from named JSON object members. Input names
	/// may be stored property names, initializer labels or nomenclature. Matching
	/// is case- and diacritic-insensitive; exact Swift names do not take precedence
	/// over aliases. Ambiguous matches are rejected. When a default exists,
	/// omitted fields keep defaults.
	/// Codable reconstruction supports immutable fields and models without defaults.
	/// - Important: This operation uses stored Swift property names as JSON keys.
	///   Custom CodingKeys or decoding can reject or ignore those keys. Use
	///   constructValue(_:fromJSON:using:) for the actual Codable representation.
	public static func construct<T: SBJStructured>(
		_ type: T.Type, fromJSON data: Data
	) throws -> T {
		let fields = try canonicalFields(object(from: data), for: type)
		return try constructViaCodable(type, fields: fields)
	}

	/// For mutable models, construct through the existing typed writable-property
	/// visitors first. This preserves default initialization and setter semantics.
	/// Immutable members are handled by the Codable path, rather than ignored.
	public static func construct<T: SBJMutableStructure>(
		_ type: T.Type, fromJSON data: Data
	) throws -> T {
		let fields = try canonicalFields(object(from: data), for: type)
		guard var candidate = type.sbjDefaultValue() else {
			return try constructViaCodable(type, fields: fields)
		}
		let writable = type.sbjMutableProperties.filter { $0.structuralMetadata.storage == .stored }
		let byName = Dictionary(uniqueKeysWithValues: writable.map {
			(($0.structuralMetadata.sourceName), $0)
		})
		// A supplied immutable field requires atomic reconstruction by Decodable.
		if fields.keys.contains(where: { byName[$0] == nil }) {
			return try constructViaCodable(type, fields: fields)
		}
		for property in type.sbjProperties {
			guard let jsonValue = fields[property.sourceName],
				  let writableProperty = byName[property.sourceName] else { continue }
			let visitor = SBJRuntimePropertyDecoder<T>(jsonValue: jsonValue)
			guard writableProperty.visitTypedProperty(with: visitor),
				  visitor.error == nil, let value = visitor.value,
				  writableProperty.setValue(value, in: &candidate) else {
				throw Failure.invalidValue(property.sourceName)
			}
		}
		try SBJInvariantCheck.validate(candidate, at: .root)
		return candidate
	}

	private static func constructViaCodable<T: SBJStructured>(
		_ type: T.Type, fields: [String: Any]
	) throws -> T {
		var representation: [String: Any] = [:]
		if let initial = type.sbjDefaultValue() as? any Encodable {
			representation = try object(from: JSONEncoder().encode(initial))
		}
		for (name, value) in fields { representation[name] = value }
		let data = try JSONSerialization.data(withJSONObject: representation, options: [.fragmentsAllowed])
		guard let candidate = try constructValue(type, fromJSON: data) as? T else { throw Failure.notDecodable }
		try SBJInvariantCheck.validate(candidate, at: .root)
		return candidate
	}
}

private final class SBJRuntimePropertyDecoder<Root: SBJStructured>: SBJTypedStructuralPropertyVisitor {
	let jsonValue: Any
	var value: Any?
	var error: Error?

	init(jsonValue: Any) { self.jsonValue = jsonValue }

	func visit<Value>(
		_ keyPath: WritableKeyPath<Root, Value>,
		metadata: SBJPropertyMetadata<Root>
	) {
		do {
			let data = try JSONSerialization.data(withJSONObject: jsonValue, options: [.fragmentsAllowed])
			value = try SBJRuntimeConstruction.constructValue(Value.self, fromJSON: data)
		} catch { self.error = error }
	}
}
