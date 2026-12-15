import Foundation
import CoreGraphics
import SBJLocalization

/// Describes how one designated initializer parameter maps to a stored property.
public struct SBJSwiftInitializerParameter: Sendable, Equatable {
    public let propertyName: String
    public let label: String?
    /// Source spelling of the initializer parameter's default value, when present.
    /// Used only to decide whether that argument may be omitted from generated Swift.
    public let defaultExpression: String?

    public init(
        propertyName: String,
        label: String?,
        defaultExpression: String? = nil
    ) {
        self.propertyName = propertyName
        self.label = label
        self.defaultExpression = defaultExpression
    }
}

/// A constructor parameter tied to its stored property and nomenclature.
/// The Swift external label is syntax; semantic names come from the property.
public struct SBJInitializerMember: Sendable, Equatable {
    public let parameter: SBJSwiftInitializerParameter
    public let title: String
    public let aliases: [String]

    public var primaryName: String { title }

    public init(parameter: SBJSwiftInitializerParameter, nomenclature: SBJNomenclature?) {
        self.init(parameter: parameter,
                  primaryName: SBJNomenclature.resolvedTitle(nomenclature, fallback: parameter.propertyName.uncamelCased),
                  aliases: nomenclature?.aliases ?? [])
    }

    init(parameter: SBJSwiftInitializerParameter, primaryName: String, aliases: [String]) {
        self.parameter = parameter
        self.title = primaryName
        self.aliases = aliases
    }

    public func matches(_ name: String) -> Bool {
        let candidates = [parameter.propertyName, parameter.label, title].compactMap { $0 } + aliases
        return candidates.contains {
            $0.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }
}

/// One initializer argument in a generated Swift construction expression.
public struct SBJSwiftArgument {
    public let label: String?
    public let expression: String
    public let summary: String?
    let matchesDefault: Bool

    public init(label: String?, expression: String, summary: String? = nil) {
        self.label = label
        self.expression = expression
        self.summary = summary
        self.matchesDefault = false
    }

    init(
        label: String?,
        expression: String,
        summary: String?,
        matchesDefault: Bool
    ) {
        self.label = label
        self.expression = expression
        self.summary = summary
        self.matchesDefault = matchesDefault
    }
}

/// Exports populated `@SBJStructure` values as reconstructable Swift source.
///
/// Formatting is kept independent of initializer selection and reconstruction.
///
/// Future design review: the encoder's package ownership is intentionally open.
/// SBJStructured currently requires SBJSwiftExpressionRepresentable, which takes
/// this concrete encoder. Before moving source formatting to a reporting or
/// encoding layer, separate shared construction metadata from formatting and
/// review the typed runtime construction contract. Do not make SBJStructure
/// depend on SBJStructuredSemantics or a report consumer.
public struct SBJSwiftEncoder {
    public init() {}

    /// A source expression reconstructing the Codable representation.
    /// The generated expression requires Foundation at its call site.
    func codableReconstructionExpression(for value: Any) -> String? {
        guard let encodable = value as? any Encodable,
              type(of: value) is any Decodable.Type,
              let bytes = try? JSONEncoder().encode(encodable) else { return nil }
        let encoded = bytes.base64EncodedString()
        return "try! JSONDecoder().decode(\(String(describing: type(of: value))).self, from: Data(base64Encoded: \(String(reflecting: encoded)))!)"
    }

    /// Produces a named declaration such as `let sample = Model(...)`.
    public func encode<T: SBJStructured>(_ value: T, named name: String) -> String {
        "let \(name.swiftIdentifier) = \(expression(for: value, nested: false))"
    }

    /// General value export. `SBJStructured` values use their structural metadata;
    /// custom values implement `SBJSwiftExpressionRepresentable`.
    public func expression<Value>(for value: Value, nested: Bool = true) -> String {
        expression(forAny: value, nested: nested)
    }

    func argument(
        _ value: Any,
        label: String?,
        info: SBJNomenclature?
    ) -> SBJSwiftArgument {
        makeArgument(value, label: label, info: info)
    }

    func argument(
        _ value: Any,
        parameter: SBJSwiftInitializerParameter,
        info: SBJNomenclature?
    ) -> SBJSwiftArgument {
        let expression = expression(forAny: value, nested: true)
        return makeArgument(
            expression: expression,
            label: parameter.label,
            info: info,
            matchesDefault: matchesDefault(
                value,
                expression: expression,
                defaultExpression: parameter.defaultExpression
            )
        )
    }

    private func makeArgument(
        _ value: Any,
        label: String?,
        info: SBJNomenclature?
    ) -> SBJSwiftArgument {
        makeArgument(expression: expression(forAny: value, nested: true), label: label, info: info)
    }

    private func makeArgument(
        expression: String,
        label: String?,
        info: SBJNomenclature?,
        matchesDefault: Bool = false
    ) -> SBJSwiftArgument {
        let summary = info?.summary?.trimmingCharacters(in: .whitespacesAndNewlines)
        return SBJSwiftArgument(
            label: label,
            expression: expression,
            summary: summary?.isEmpty == false ? summary : nil,
            matchesDefault: matchesDefault
        )
    }

    private func matchesDefault(
        _ value: Any,
        expression: String,
        defaultExpression: String?
    ) -> Bool {
        guard let defaultExpression else { return false }
        let rendered = canonicalExpression(expression)
        let declared = canonicalExpression(defaultExpression)
        if rendered == declared { return true }

        // Empty collection defaults are commonly written as `.init()` even though
        // the clearer exported spelling is `[]` / `[:]`.
        if declared == ".init()" {
            if let kind = SBJStructuralType.container(of: type(of: value)),
               let container = value as? any SBJStructuralValueContainer {
                switch kind {
                case .array, .set, .dictionary:
                    return container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil).isEmpty
                case .optional: return false
                }
            }

        }
        return false
    }

    private func canonicalExpression(_ expression: String) -> String {
        expression.filter { !$0.isWhitespace }
    }

    func structuredExpression(
        typeName: String,
        nested: Bool,
        arguments: [SBJSwiftArgument]
    ) -> String {
        let constructor = nested ? ".init" : typeName
        let arguments = argumentsOmittingDefaults(arguments)
        guard !arguments.isEmpty else { return "\(constructor)()" }

        let body = arguments.map(render(argument:)).joined(separator: ",\n")
        return "\(constructor)(\n\(indent(body))\n)"
    }

    /// A standalone expression that recreates a default-constructible mutable
    /// structure by assigning all its coded stored properties.
    func mutableStructureExpression(
        typeName: String,
        assignments: [(name: String, expression: String)]
    ) -> String {
        let statements = ["var value = \(typeName)()"]
            + assignments.map { "value.\($0.name) = \($0.expression)" }
            + ["return value"]
        return "{\n\(indent(statements.joined(separator: "\n")))\n}()"
    }

    private func expression(forAny value: Any, nested: Bool) -> String {
        if let kind = SBJStructuralType.container(of: type(of: value)),
           let container = value as? any SBJStructuralValueContainer {
            return containerExpression(container, kind: kind)
        }
        if let representable = value as? any SBJSwiftExpressionRepresentable {
            return representable.sbjSwiftExpression(using: self, nested: nested)
        }

        // Intentional built-in syntax table for Swift/Foundation primitives.
        // Custom SBJ/application value types must use
        // `SBJSwiftExpressionRepresentable` rather than adding concrete cases here.
        if let value = value as? String { return String(reflecting: value) }
        if let value = value as? Character { return String(reflecting: value) }
        if let value = value as? Bool { return value ? "true" : "false" }
        if type(of: value) == Decimal.self, let value = value as? Decimal {
            if value.isNaN { return "Decimal.nan" }
            return "Decimal(string: \(String(reflecting: NSDecimalNumber(decimal: value).stringValue)), locale: Locale(identifier: \"en_US_POSIX\"))!"
        }
        if let value = value as? Int { return String(value) }
        if let value = value as? Int8 { return String(value) }
        if let value = value as? Int16 { return String(value) }
        if let value = value as? Int32 { return String(value) }
        if let value = value as? Int64 { return String(value) }
        if let value = value as? UInt { return String(value) }
        if let value = value as? UInt8 { return String(value) }
        if let value = value as? UInt16 { return String(value) }
        if let value = value as? UInt32 { return String(value) }
        if let value = value as? UInt64 { return String(value) }
        if let value = value as? Float { return floatingPointExpression(value) }
        if let value = value as? Double { return floatingPointExpression(value) }
        if let value = value as? CGFloat { return floatingPointExpression(value) }

        if let value = value as? URL { return urlExpression(value) }
        if let value = value as? UUID { return "UUID(uuidString: \(String(reflecting: value.uuidString)))!" }
        if let value = value as? Date { return "Date(timeIntervalSinceReferenceDate: \(floatingPointExpression(value.timeIntervalSinceReferenceDate)))" }
        if let value = value as? Data { return dataExpression(value) }

        if let associated = value as? any SBJStructuredEnum {
            return associatedExpression(associated)
        }
        if let identifiable = value as? any SBJEnumCaseIdentifiable {
            return ".\(identifiable.sbjCaseName)"
        }
        return "/* Unsupported Swift source type: \(type(of: value)) */"
    }


    private func urlExpression(_ value: URL) -> String {
        if value.isFileURL {
            return "URL(fileURLWithPath: \(String(reflecting: value.path)))"
        }
        return "URL(string: \(String(reflecting: value.absoluteString)))!"
    }

    private func dataExpression(_ value: Data) -> String {
        guard !value.isEmpty else { return "Data()" }
        return "Data([\(value.map(String.init).joined(separator: ", "))])"
    }

    public func floatingPointExpression<T: BinaryFloatingPoint>(_ value: T) -> String {
        if value.isNaN { return ".nan" }
        if value == .infinity { return ".infinity" }
        if value == -.infinity { return "-.infinity" }
        return String(describing: value)
    }

    private func containerExpression(_ container: any SBJStructuralValueContainer, kind: SBJStructuralType.Container) -> String {
        let children = container.sbjStructuralChildren(itemTitleKey: nil, identityKeyPath: nil)
        let expressions: [String]
        switch kind {
        case .optional:
            return children.first.map { expression(forAny: $0.value, nested: true) } ?? "nil"
        case .array:
            expressions = children.map { child in
                let result = expression(forAny: child.value, nested: true)
                return result == ".init()" ? expression(forAny: child.value, nested: false) : result
            }
        case .set:
            expressions = children.map { expression(forAny: $0.value, nested: true) }.sorted()
        case .dictionary:
            expressions = children.compactMap { child in
                guard let key = child.dictionaryKey else { return nil }
                return "\(expression(forAny: key, nested: true)): \(expression(forAny: child.value, nested: true))"
            }.sorted()
            if expressions.isEmpty { return "[:]" }
        }
        guard !expressions.isEmpty else { return "[]" }
        return "[\n\(indent(expressions.joined(separator: ",\n")))\n]"
    }

    private func associatedExpression<Root: SBJStructuredEnum>(_ value: Root) -> String {
        guard let active = Root.sbjAssociatedCases.first(where: { $0.matches(value) }) else { return ".\(value.sbjCaseName)" }
        let arguments = zip(active.associatedValues, value.sbjActiveAssociatedChildren()).map { property, part in
            let expression = expression(forAny: part.value, nested: true)
            return property.constructorLabel.map { "\($0): \(expression)" } ?? expression
        }
        return enumCase(active.sourceName, arguments: arguments)
    }

    private func enumCase(_ name: String, arguments: [String]) -> String {
        guard !arguments.isEmpty else { return ".\(name)" }
        if arguments.count == 1, !arguments[0].contains("\n") {
            return ".\(name)(\(arguments[0]))"
        }
        return ".\(name)(\n\(indent(arguments.joined(separator: ",\n")))\n)"
    }

    private func argumentsOmittingDefaults(
        _ arguments: [SBJSwiftArgument]
    ) -> [SBJSwiftArgument] {
        var keep = Array(repeating: false, count: arguments.count)
        var laterUnlabeledArgumentMustBeEmitted = false

        for index in arguments.indices.reversed() {
            let argument = arguments[index]
            if let _ = argument.label {
                keep[index] = !argument.matchesDefault
            } else if !argument.matchesDefault || laterUnlabeledArgumentMustBeEmitted {
                // An unlabeled default cannot be skipped when a later unlabeled
                // parameter is emitted; doing so would shift positional arguments.
                keep[index] = true
                laterUnlabeledArgumentMustBeEmitted = true
            }
        }

        return zip(arguments, keep).compactMap { argument, shouldKeep in
            shouldKeep ? argument : nil
        }
    }

    private func render(argument: SBJSwiftArgument) -> String {
        var lines: [String] = []
        if let summary = argument.summary {
            lines.append(contentsOf: summary
                .split(whereSeparator: \.isNewline)
                .map { "// \($0.trimmingCharacters(in: .whitespaces))" })
        }

        let value = argument.expression
        if let label = argument.label {
            lines.append("\(label): \(value)")
        } else {
            lines.append(value)
        }
        return lines.joined(separator: "\n")
    }

    private func indent(_ value: String) -> String {
        value.split(separator: "\n", omittingEmptySubsequences: false)
            .map { "\t\($0)" }
            .joined(separator: "\n")
    }
}
