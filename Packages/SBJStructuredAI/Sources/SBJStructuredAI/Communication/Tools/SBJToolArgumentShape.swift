import Foundation
import CoreFoundation

/// Validates closed provider-neutral argument schemas before decoding.
enum SBJToolArgumentShape {
    /// Validate only the simple closed JSON schema vocabulary we generate.
    /// JSONDecoder alone would silently ignore unknown operation fields.
    static func validate(_ value: Any, schema raw: Any, depth: Int) throws {
        guard depth <= 12, let schema = raw as? [String: Any], let type = schema["type"] as? String else {
            throw SBJSchemaFailure.invalidSelection("Invalid or overly nested tool argument.")
        }
        func invalid() -> SBJSchemaFailure { .invalidSelection("Tool arguments do not match the registered schema.") }
        switch type {
        case "object":
            guard let object = value as? [String: Any], let fields = schema["properties"] as? [String: Any],
                  let required = schema["required"] as? [String], required.allSatisfy({ object[$0] != nil }),
                  object.keys.allSatisfy({ fields[$0] != nil }) else { throw invalid() }
            for (key, item) in object { try validate(item, schema: fields[key]!, depth: depth + 1) }
        case "array":
            guard let items = value as? [Any], items.count <= 64, let itemSchema = schema["items"] else { throw invalid() }
            for item in items { try validate(item, schema: itemSchema, depth: depth + 1) }
        case "string":
            guard let string = value as? String else { throw invalid() }
            if let allowed = schema["enum"] as? [String], !allowed.contains(string) { throw invalid() }
        case "boolean":
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { throw invalid() }
        case "integer":
            guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue.isFinite, number.doubleValue.rounded(.towardZero) == number.doubleValue else { throw invalid() }
        default: throw invalid()
        }
    }

}
