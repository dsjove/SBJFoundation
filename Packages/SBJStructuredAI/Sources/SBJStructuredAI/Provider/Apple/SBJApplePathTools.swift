#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels
import SBJStructuredSemantics

/// Native dynamic schemas use GeneratedContent directly. No JSON Schema or
/// model-produced JSON strings are needed. An exact component is one of two
/// disjoint object shapes; the same shapes occur in native tool results.
/// https://developer.apple.com/documentation/foundationmodels/dynamicgenerationschema
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
private enum SBJNativeTransformationKind: String, CaseIterable {
	case write, remove, insert, move
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathSchema {
	private typealias D = DynamicGenerationSchema
	private typealias P = D.Property
	private static func property(_ name: String, _ schema: D, optional: Bool = false, description: String? = nil) -> P {
		.init(name: name, description: description, schema: schema, isOptional: optional)
	}
	private static func object(_ name: String, _ fields: [P]) -> D {
		.init(name: name, description: nil, properties: fields)
	}
	private static func choice(_ name: String, _ choices: [D]) -> D {
		.init(name: name, description: nil, anyOf: choices)
	}
	private static func array(_ element: D, minimum: Int? = nil, maximum: Int? = nil) -> D {
		.init(arrayOf: element, minimumElements: minimum, maximumElements: maximum)
	}
	private static func literal(_ value: String) -> D {
		.init(type: String.self, guides: [.anyOf([value])])
	}
	private static var text: D { .init(type: String.self) }
	private static var ordinal: D { .init(type: Int.self) }
	private static var number: D { .init(type: Double.self) }
	private static var component: D { .init(referenceTo: "PathComponent") }
	private static var path: D { array(component) }

	static func parameters(for tool: SBJPathTool) throws -> GenerationSchema {
		var dependencies: [D] = []
		if tool != .resolve {
			dependencies.append(choice("PathComponent", [
				object("KeyComponent", [property("key", text, description: "Literal key, even if numeric")]),
				object("OrdinalComponent", [property("ordinal", ordinal, description: "One-based position")])
			]))
		}
		// Use finite named schemas rather than recursive macro expansion or
		// unchecked recursive strings. Composite depth and node count are
		// independently checked by deterministic decoding.
		let acceptsValue = [.write, .transform].contains(tool)
		if acceptsValue {
			for depth in 0...12 {
				let suffix = String(depth)
				func variant(_ kind: String, _ value: D) -> D {
					object("Value_\(kind)_\(suffix)", [property("kind", literal(kind)), property("value", value)])
				}
				var alternatives = [
					variant("null", .null), variant("bool", .init(type: Bool.self)),
					// GeneratedContent numbers are Double; strings preserve
					// the full exact Int64/UInt64/Decimal ranges.
					variant("signed", text), variant("unsigned", text),
					variant("number", number), variant("decimal", text),
					variant("text", text), variant("date", number),
					variant("url", text), variant("data", text),
					variant("measurement", object("Measurement_\(suffix)", [property("amount", text), property("unit", text)]))
				]
				if depth < 12 {
					let child = D(referenceTo: "Value_\(depth + 1)")
					let field = object("Field_\(suffix)", [property("name", text), property("value", child)])
					dependencies.append(field)
					let fields = array(D(referenceTo: "Field_\(suffix)"), maximum: 512)
					alternatives += [
						variant("array", array(child, maximum: 512)),
						variant("object", fields),
						variant("dictionary", array(object("Entry_\(suffix)", [property("key", child), property("value", child)]), maximum: 512)),
						variant("enumeration", object("Enumeration_\(suffix)", [property("caseName", text), property("payload", array(.init(referenceTo: "Field_\(suffix)"), maximum: 512))]))
					]
				}
				dependencies.append(choice("Value_\(suffix)", alternatives))
			}
		}
		let value = D(referenceTo: "Value_0")
		func destination(_ insertion: Bool) -> D {
			let prefix = insertion ? "Insertion" : "Movement"
			let names = insertion ? ["first", "last"] : ["first", "last", "up", "down"]
			return choice(prefix + "Destination", [
				object(prefix + "Ordinal", [property("kind", literal("ordinal")), property("ordinal", ordinal)])
			] + names.map { object(prefix + $0, [property("kind", literal($0))]) })
		}
		func fields(_ operation: SBJNativeTransformationKind) -> [P] {
			var fields = [property("path", path, description: "Exact resolved key path")]
			switch operation {
			case .write: fields.append(property("value", value))
			case .remove: fields.append(property("member", component, optional: true, description: "Immediate member; omit to clear collection or optional"))
			case .insert:
				fields += [property("destination", destination(true)), property("value", value, optional: true, description: "Omit for declared default")]
			case .move:
				fields += [property("member", component), property("destination", destination(false))]
			}
			return fields
		}
		let root: D
		switch tool {
		case .resolve:
			root = object("ResolveArguments", [property("keys", array(text), description: "Approximate keys in ownership order")])
		case .transform:
			let operations = SBJNativeTransformationKind.allCases
			let alternatives = operations.map { operation in
				object("Operation_" + operation.rawValue, [property("operation", literal(operation.rawValue))] + fields(operation))
			}
			root = object("BatchArguments", [property("operations", array(choice("Operation", alternatives), minimum: 1, maximum: 64))])
		case .write: root = object("writeArguments", fields(.write))
		case .read, .describe: root = object(tool.rawValue + "Arguments", [property("path", path, description: "Exact path to one target, not sibling paths")])
		}
		return try GenerationSchema(root: root, dependencies: dependencies)
	}
}

/// Convert native typed generated content to the canonical semantic language.
/// This does not parse a text serialization, infer selectors, or grant authority.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
enum SBJNativePathArguments {
	private static func fields(_ content: GeneratedContent) throws -> [String: GeneratedContent] {
		guard case .structure(let fields, _) = content.kind else { throw SBJAIError.unsupportedModelInput }
		return fields
	}
	private static func required(_ fields: [String: GeneratedContent], _ key: String) throws -> GeneratedContent {
		guard let value = fields[key] else { throw SBJAIError.unsupportedModelInput }
		return value
	}
	private static func string(_ content: GeneratedContent) throws -> String {
		guard case .string(let value) = content.kind else { throw SBJAIError.unsupportedModelInput }
		return value
	}
	private static func array(_ content: GeneratedContent) throws -> [GeneratedContent] {
		guard case .array(let values) = content.kind else { throw SBJAIError.unsupportedModelInput }
		return values
	}
	private static func ordinal(_ content: GeneratedContent) throws -> Int {
		guard case .number(let value) = content.kind, let integer = Int(exactly: value), integer > 0 else { throw SBJAIError.unsupportedModelInput }
		return integer
	}
	private static func member(_ content: GeneratedContent) throws -> SBJSemanticMemberReference {
		let f = try fields(content)
		guard f.count == 1 else { throw SBJAIError.unsupportedModelInput }
		if let key = f["key"] { return .key(try string(key)) }
		if let position = f["ordinal"] { return .ordinal(try ordinal(position)) }
		throw SBJAIError.unsupportedModelInput
	}
	private static func path(_ content: GeneratedContent) throws -> SBJResolvedKeyPath {
		try .init(components: array(content).map {
			switch try member($0) {
			case .key(let key): return .key(key)
			case .ordinal(let n): return .ordinal(n)
			}
		})
	}
	private static func destination(_ content: GeneratedContent) throws -> SBJSemanticMoveDestination {
		let f = try fields(content), kind = try string(required(f, "kind"))
		if kind == "ordinal", f.count == 2 { return .ordinal(try ordinal(required(f, "ordinal"))) }
		guard f.count == 1 else { throw SBJAIError.unsupportedModelInput }
		switch kind {
		case "first": return .first
		case "last": return .last
		case "up": return .up
		case "down": return .down
		default: throw SBJAIError.unsupportedModelInput
		}
	}
	static func request(_ tool: SBJPathTool, _ content: GeneratedContent) throws -> SBJPathRequest {
		guard content.isComplete else { throw SBJAIError.unsupportedModelInput }
		let f = try fields(content)
		let request: SBJPathRequest
		// Do not accept undeclared fields even if a provider constructs arguments
		// outside constrained generation. Tool schemas are not authorization.
		switch tool {
		case .resolve:
			try shape(f, required: ["keys"])
			request = .resolve(keys: try array(required(f, "keys")).map(string))
		case .describe:
			try shape(f, required: ["path"])
			request = .describe(path: try path(required(f, "path")))
		case .write:
			try shape(f, required: ["path", "value"])
			var remaining = 512
			request = .write(path: try path(required(f, "path")), value: try operand(required(f, "value"), depth: 0, remaining: &remaining))
		case .read:
			try shape(f, required: ["path"])
			request = .read(path: try path(required(f, "path")))
		case .transform:
			try shape(f, required: ["operations"])
			let items = try array(required(f, "operations"))
			guard !items.isEmpty, items.count <= 64 else { throw SBJAIError.unsupportedModelInput }
			request = .transform(try items.map {
				let operation = try fields($0)
				guard let kind = SBJNativeTransformationKind(rawValue: try string(required(operation, "operation"))) else { throw SBJAIError.unsupportedModelInput }
				return try transformation(kind, operation)
			})
		}
		try tool.validate(request)
		return request
	}
	private static func shape(_ fields: [String: GeneratedContent], required: Set<String>, optional: Set<String> = []) throws {
		let keys = Set(fields.keys)
		guard required.isSubset(of: keys), keys.isSubset(of: required.union(optional)) else { throw SBJAIError.unsupportedModelInput }
	}
	private static func transformation(_ tool: SBJNativeTransformationKind, _ f: [String: GeneratedContent]) throws -> SBJSemanticTransformation {
		switch tool {
		case .write: try shape(f, required: ["operation", "path", "value"])
		case .remove: try shape(f, required: ["operation", "path"], optional: ["member"])
		case .insert: try shape(f, required: ["operation", "path", "destination"], optional: ["value"])
		case .move: try shape(f, required: ["operation", "path", "member", "destination"])
		}
		let target = try path(required(f, "path"))
		var remaining = 512
		switch tool {
		case .write: return .write(path: target, value: try operand(required(f, "value"), depth: 0, remaining: &remaining))
		case .remove:
			if let selected = f["member"], selected.kind != .null { return .removeMember(collection: target, member: try member(selected)) }
			return .remove(path: target)
		case .insert:
			let destination: SBJSemanticInsertDestination
			switch try self.destination(required(f, "destination")) {
			case .ordinal(let n): destination = .ordinal(n)
			case .first: destination = .first
			case .last: destination = .last
			default: throw SBJAIError.unsupportedModelInput
			}
			let value = try f["value"].flatMap { $0.kind == .null ? nil : try operand($0, depth: 0, remaining: &remaining) }
			return .insert(collection: target, destination: destination, value: value)
		case .move:
			return .move(collection: target, member: try member(required(f, "member")), destination: try destination(required(f, "destination")))
		}
	}
	// Measurements and decimal operands share the exact decimal literal contract.
	private static func decimal(_ text: String) throws -> Decimal {
		guard text.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$"#, options: .regularExpression) != nil,
			  let n = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")), !n.isNaN else { throw SBJAIError.unsupportedModelInput }
		return n
	}
	private static func operand(_ content: GeneratedContent, depth: Int, remaining: inout Int) throws -> SBJSchemaValue {
		guard depth <= 12, remaining > 0 else { throw SBJSchemaFailure.resourceLimit }
		remaining -= 1
		let f = try fields(content)
		guard f.count == 2 else { throw SBJAIError.unsupportedModelInput }
		let kind = try string(required(f, "kind")), value = try required(f, "value")
		func number() throws -> Double {
			guard case .number(let n) = value.kind, n.isFinite else { throw SBJAIError.unsupportedModelInput }
			return n
		}
		func literal() throws -> String { try string(value) }
		func named(_ content: GeneratedContent) throws -> [String: SBJSchemaValue] {
			var result: [String: SBJSchemaValue] = [:]
			for item in try array(content) {
				let field = try fields(item), name = try string(required(field, "name"))
				guard field.count == 2, !name.isEmpty, result[name] == nil else { throw SBJAIError.unsupportedModelInput }
				result[name] = try operand(required(field, "value"), depth: depth + 1, remaining: &remaining)
			}
			return result
		}
		switch kind {
		case "null": guard case .null = value.kind else { throw SBJAIError.unsupportedModelInput }; return .null
		case "bool": guard case .bool(let b) = value.kind else { throw SBJAIError.unsupportedModelInput }; return .bool(b)
		case "signed": guard let n = Int64(try literal()) else { throw SBJAIError.unsupportedModelInput }; return .signed(n)
		case "unsigned": guard let n = UInt64(try literal()) else { throw SBJAIError.unsupportedModelInput }; return .unsigned(n)
		case "decimal": return .decimal(try decimal(literal()))
		case "measurement":
			let measurement = try fields(value)
			try shape(measurement, required: ["amount", "unit"])
			return .measurement(amount: try decimal(string(required(measurement, "amount"))), unit: try string(required(measurement, "unit")))
		case "number": return .number(try number())
		case "text": return .text(try literal())
		case "date": return .date(Date(timeIntervalSince1970: try number()))
		case "url": guard let url = URL(string: try literal()), url.scheme != nil else { throw SBJAIError.unsupportedModelInput }; return .url(url)
		case "data": guard let data = Data(base64Encoded: try literal()) else { throw SBJAIError.unsupportedModelInput }; return .data(data)
		case "array": return .array(try array(value).map { try operand($0, depth: depth + 1, remaining: &remaining) })
		case "object": return .object(try named(value))
		case "dictionary":
			return .dictionary(try array(value).map {
				let entry = try fields($0)
				try shape(entry, required: ["key", "value"])
				let key = try operand(required(entry, "key"), depth: depth + 1, remaining: &remaining)
				let value = try operand(required(entry, "value"), depth: depth + 1, remaining: &remaining)
				return .init(key: key, value: value)
			})
		case "enumeration":
			let e = try fields(value), name = try string(required(e, "caseName"))
			guard e.count == 2, !name.isEmpty else { throw SBJAIError.unsupportedModelInput }
			return .enumeration(caseName: name, payload: try named(required(e, "payload")))
		default: throw SBJAIError.unsupportedModelInput
		}
	}
}

/// Apple performs constrained argument generation and reinserts the typed
/// GeneratedContent result into the same session; no continuation prompt.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
struct SBJNativePathTool: Tool {
	let operation: SBJPathTool
	@SessionProperty(\.sbjActiveTurn)
	private var activeTurn
	let parameters: GenerationSchema
	var name: String { operation.rawValue }
	var description: String { operation.explanation }
	typealias Arguments = GeneratedContent

	init(operation: SBJPathTool) throws {
		self.operation = operation
		parameters = try SBJNativePathSchema.parameters(for: operation)
	}

	@concurrent
	func call(arguments: GeneratedContent) async throws -> GeneratedContent {
		guard let activeTurn else { throw CancellationError() }
		return try await dispatch(arguments: arguments, turn: activeTurn)
	}

	/// The same deterministic adapter can be exercised without running the
	/// model. SessionProperty is only accessed inside the native callback.
	/// The actor exchange ID is local: Apple exposes its own tool invocation
	/// ID to the profile lifecycle hooks, not Tool.call(arguments:).
	func dispatch(arguments: GeneratedContent, turn: SBJNativeTurnContext) async throws -> GeneratedContent {
		try await turn.checkActive()
		let request: SBJPathRequest
		// Only argument decoding failures are recoverable here. Never catch
		// execution errors or cancellation as if they were malformed arguments.
		do {
			request = try SBJNativePathArguments.request(operation, arguments)
		} catch SBJAIError.unsupportedModelInput {
			try await turn.checkActive()
			return SBJEncodingNode.object(["status": .string("failure"), "reason": .string("invalidArguments")]).nativeContent
		} catch SBJSchemaFailure.resourceLimit {
			try await turn.checkActive()
			return SBJPathResponse.failure(.init(path: nil, reason: .resourceLimit)).encodingNode.nativeContent
		}
		let response = try await turn.execute(.init(
			id: UUID().uuidString, name: name, request: request, argumentDescription: arguments.jsonString
		))
		return response.encodingNode.nativeContent
	}
}

/// Direct construction from a deterministic evidence tree, not JSON parsing.
/// Numbers with precision requirements are already represented as exact literal
/// strings by the semantic projection. Apple's GeneratedContent number is Double.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJEncodingNode {
	var nativeContent: GeneratedContent {
		switch self {
		case .null: .init(kind: .null)
		case .boolean(let b): .init(kind: .bool(b))
		case .string(let s): .init(kind: .string(s))
		case .number(let s):
			if let value = Double(s), value.isFinite { .init(kind: .number(value)) }
			else { .init(kind: .string(s)) }
		case .array(let a): .init(kind: .array(a.map(\.nativeContent)))
		case .object(let o): .init(kind: .structure(properties: o.mapValues(\.nativeContent), orderedKeys: o.keys.sorted()))
		}
	}
}
#endif
