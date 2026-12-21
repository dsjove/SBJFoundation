import Foundation
import SBJStructure
import SBJStructuredSemantics

struct SBJWireScalar: Codable, Sendable {
    enum Kind: String, Codable, CaseIterable, Sendable {
        case null, bool, signed, unsigned, number, decimal, text, date, url, data, array, object, dictionary, enumeration
    }
    let kind: Kind
    let value: String

    func decodeValue(index: Int) throws -> SBJSchemaValue {
        var remaining = 512
        return try decodeValue(index: index, depth: 0, remaining: &remaining)
    }

    private struct Field: Decodable {
        let name: String
        let value: SBJWireScalar
    }
    private struct Entry: Decodable {
        let key: SBJWireScalar
        let value: SBJWireScalar
    }
    private struct Enumeration: Decodable {
        let caseName: String
        let payload: [Field]
    }

    private func decodeValue(index: Int, depth: Int, remaining: inout Int) throws -> SBJSchemaValue {
        guard depth <= 12, remaining > 0 else { throw SBJSchemaFailure.resourceLimit }
        remaining -= 1
        func fields(_ items: [Field]) throws -> [String: SBJSchemaValue] {
            var result: [String: SBJSchemaValue] = [:]
            for item in items {
                guard !item.name.isEmpty, result[item.name] == nil else { throw SBJSchemaFailure.invalidSelection("Duplicate or empty operand field") }
                result[item.name] = try item.value.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
            }
            return result
        }
        let decoder = JSONDecoder()
        let bytes = Data(value.utf8)
        func invalid() -> SBJSchemaFailure { .invalidArgument(index: index, expectedType: kind.rawValue, diagnostic: "Invalid literal for the declared scalar kind.") }
        switch kind {
        case .array:
            let items = try decoder.decode([SBJWireScalar].self, from: bytes)
            return .array(try items.map { try $0.decodeValue(index: index, depth: depth + 1, remaining: &remaining) })
        case .object:
            return .object(try fields(decoder.decode([Field].self, from: bytes)))
        case .dictionary:
            let items = try decoder.decode([Entry].self, from: bytes)
            return .dictionary(try items.map { item in
                let key = try item.key.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
                let value = try item.value.decodeValue(index: index, depth: depth + 1, remaining: &remaining)
                return .init(key: key, value: value)
            })
        case .enumeration:
            let item = try decoder.decode(Enumeration.self, from: bytes)
            guard !item.caseName.isEmpty else { throw invalid() }
            return .enumeration(caseName: item.caseName, payload: try fields(item.payload))
        case .null:
            guard value.isEmpty else { throw invalid() }; return .null
        case .bool:
            if value == "true" { return .bool(true) }; if value == "false" { return .bool(false) }; throw invalid()
        case .signed:
            guard let v = Int64(value) else { throw invalid() }; return .signed(v)
        case .unsigned:
            guard let v = UInt64(value) else { throw invalid() }; return .unsigned(v)
        case .number:
            guard let v = Double(value), v.isFinite else { throw invalid() }; return .number(v)
        case .decimal:
            // Decimal(string:) can accept a numeric prefix; require full syntax first.
            guard value.range(of: #"^[+-]?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?$"#, options: .regularExpression) != nil,
                  let v = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")), !v.isNaN else { throw invalid() }
            return .decimal(v)
        case .text: return .text(value)
        case .date:
            guard let v = Double(value), v.isFinite else { throw invalid() }; return .date(Date(timeIntervalSince1970: v))
        case .url:
            guard let v = URL(string: value), v.scheme != nil else { throw invalid() }; return .url(v)
        case .data:
            guard let v = Data(base64Encoded: value) else { throw invalid() }; return .data(v)
        }
    }
}

