import Foundation
import SBJLocalization

/// A method's overload identity within its declaring type. Display names and
/// local argument names are not identities. Type names are runtime-qualified;
/// identifiers are not a persistence format across changes to Swift declarations.
public struct SBJMethodIdentifier: Hashable, Sendable {
    public struct Parameter: Hashable, Sendable {
        public let label: String?
        public let typeName: String

        public init(label: String?, typeName: String) {
            self.label = label
            self.typeName = typeName
        }
    }

    public let sourceName: String
    public let parameters: [Parameter]
    public let returnTypeName: String

    public init(sourceName: String, parameters: [Parameter], returnTypeName: String) {
        self.sourceName = sourceName
        self.parameters = parameters
        self.returnTypeName = returnTypeName
    }
}

/// Structural methods are independent of the property schema and its stored
/// state. The macro supplies concrete Swift invocation closures; manually
/// implemented conformances can provide the same metadata explicitly.
public protocol SBJMethodProviding {
    static var sbjMethods: [SBJMethodMetadata<Self>] { get }
    static var _sbjDeclaredMethods: [SBJMethodMetadata<Self>] { get }

    /// A non-nil semantic definition opts the method into structural discovery.
    /// An explicit override can distinguish overloads.
    static func methodNomenclature(for method: SBJMethodIdentifier) -> SBJNomenclature?
    static func _sbjDeclaredMethodNomenclature(named name: String) -> SBJNomenclature?

    /// Declares execution effects independently of the Swift receiver convention.
    static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect
}

public extension SBJMethodProviding {
    static var sbjMethods: [SBJMethodMetadata<Self>] { _sbjDeclaredMethods }
    static var _sbjDeclaredMethods: [SBJMethodMetadata<Self>] { [] }

    static func _sbjDeclaredMethodNomenclature(named name: String) -> SBJNomenclature? { nil }

    static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect { .unspecified }

    static func methodNomenclature(for method: SBJMethodIdentifier) -> SBJNomenclature? {
        _sbjDeclaredMethodNomenclature(named: method.sourceName)
    }

    static func methodMetadata(for identifier: SBJMethodIdentifier) -> SBJMethodMetadata<Self>? {
        let matches = sbjMethods.filter { $0.definition.identifier == identifier }
        return matches.count == 1 ? matches[0] : nil
    }
}

/// An argument's actual Swift type and presentation metadata. Defaulted
/// arguments are identified, but invocation requires explicit values for all
/// arguments; Swift default expressions are never evaluated as text.
public struct SBJMethodParameter: Sendable {
    public let name: String
    public let label: String?
    public let valueType: Any.Type
    /// Swift source spelling for documentation, not an executable expression.
    public let defaultExpression: String?
    public var hasDefault: Bool { defaultExpression != nil }
    public let nomenclature: SBJNomenclature?
    public var primaryName: String { SBJNomenclature.resolvedTitle(nomenclature, fallback: name.uncamelCased) }
    public var displayName: String { primaryName }
    public var aliases: [String] { nomenclature?.aliases ?? [] }

    public init(name: String, label: String?, valueType: Any.Type, defaultExpression: String?, nomenclature: SBJNomenclature? = nil) {
        self.name = name
        self.label = label
        self.valueType = valueType
        self.defaultExpression = defaultExpression
        self.nomenclature = nomenclature
    }

    fileprivate func resolving(_ info: SBJNomenclature?) -> Self {
        let supplied = info ?? nomenclature
        let resolved = SBJNomenclatureResolver.resolve(supplied, for: valueType)
        return .init(name: name, label: label, valueType: valueType, defaultExpression: defaultExpression, nomenclature: resolved)
    }
}

/// Instance-independent method information suitable for catalogs, editors and
/// semantic discovery. No receiver, executable closure or runtime value is stored here.
public struct SBJMethodDefinition: Sendable {
    public let identifier: SBJMethodIdentifier
    public let parameters: [SBJMethodParameter]
    public let returnType: Any.Type
    public let isMutating: Bool
    public let effect: SBJStructuralMethodEffect
    public let isThrowing: Bool
    public let visibility: SBJPropertyVisibility
    public let nomenclature: SBJNomenclature
    public var sourceName: String { identifier.sourceName }
    public var primaryName: String { SBJNomenclature.resolvedTitle(nomenclature, fallback: sourceName.uncamelCased) }
    public var displayName: String { primaryName }
    public var aliases: [String] { nomenclature.aliases }
    public var returnsValue: Bool { returnType != Void.self }

    /// Decode an ordered JSON array into the declared Swift types. This is an
    /// optional bridge for untyped consumers, not a requirement for methods.
    /// A non-Decodable argument can still be supplied as a typed Swift value.
    public func decodeArguments(fromJSON data: Data) throws -> [Any] {
        guard let array = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [Any] else {
            throw SBJMethodInvocationError.expectedArgumentArray
        }
        guard array.count == parameters.count else {
            throw SBJMethodInvocationError.argumentCount(expected: parameters.count, actual: array.count)
        }
        return try zip(parameters.indices, array).map { index, element in
            guard let type = parameters[index].valueType as? any Decodable.Type else {
                throw SBJMethodInvocationError.argumentNotDecodable(index: index)
            }
            do {
                let encoded = try JSONSerialization.data(withJSONObject: element, options: [.fragmentsAllowed])
                return try JSONDecoder().decode(type, from: encoded) as Any
            } catch {
                throw SBJMethodInvocationError.invalidArgument(index: index)
            }
        }
    }
}

public enum SBJMethodInvocationError: Error, Equatable {
    case unknownMethod
    case unsupportedReceiver
    case argumentCount(expected: Int, actual: Int)
    case invalidArgument(index: Int)
    case expectedArgumentArray
    case argumentNotDecodable(index: Int)
    case missingReceiver
    case ambiguousReceiver
    case immutableReceiver
}

/// Checked access to the values provided by a caller. Generated closures use
/// the actual declared Swift types to recover arguments before calling the method.
public struct SBJMethodArguments {
    private let values: [Any]

    fileprivate init(_ values: [Any]) { self.values = values }

    public func value<Value>(at index: Int, as type: Value.Type) throws -> Value {
        guard values.indices.contains(index), let typed = values[index] as? Value else {
            throw SBJMethodInvocationError.invalidArgument(index: index)
        }
        return typed
    }
}

/// A returned receiver and the method result. `Void` is boxed as `Any` for
/// methods without a result; optional nil results retain their optional type.
public struct SBJMethodInvocationResult<Root> {
    public let receiver: Root
    public let value: Any

    public init(receiver: Root, value: Any) {
        self.receiver = receiver
        self.value = value
    }
}

/// Type-preserving receiver with a generated, checked invocation closure.
/// Discovery does not imply permission to invoke or safety to preview. Copying
/// a value does not isolate reference members or external side effects.
public struct SBJMethodMetadata<Root: SBJMethodProviding> {
    public let definition: SBJMethodDefinition
    private let invokeMethod: (inout Root, SBJMethodArguments) throws -> Any

    public init?(sourceName: String, parameters: [SBJMethodParameter], returnType: Any.Type,
                isMutating: Bool, isThrowing: Bool, visibility: SBJPropertyVisibility,
                invoke: @escaping (inout Root, SBJMethodArguments) throws -> Any) {
        let identifier = SBJMethodIdentifier(sourceName: sourceName,
            parameters: parameters.map { .init(label: $0.label, typeName: String(reflecting: $0.valueType)) },
            returnTypeName: String(reflecting: returnType))
        guard let nomenclature = Root.methodNomenclature(for: identifier) else { return nil }
        self.definition = .init(identifier: identifier,
            parameters: parameters.map { $0.resolving(nomenclature.children[$0.name]) },
            returnType: returnType, isMutating: isMutating, effect: Root.methodEffect(for: identifier), isThrowing: isThrowing, visibility: visibility,
            nomenclature: nomenclature)
        self.invokeMethod = invoke
    }

    /// Executes against a local receiver. A thrown method or failed invariant
    /// does not return a replacement receiver. This is not a general rollback
    /// guarantee for reference semantics, global state or I/O.
    public func invoking(on receiver: Root, arguments: [Any]) throws -> SBJMethodInvocationResult<Root> {
        guard arguments.count == definition.parameters.count else {
            throw SBJMethodInvocationError.argumentCount(expected: definition.parameters.count, actual: arguments.count)
        }
        var candidate = receiver
        let result = try invokeMethod(&candidate, .init(arguments))
        if definition.isMutating, let checkable = candidate as? any SBJInvariantCheckable {
            try checkable.invariant(at: .root)
        }
        return .init(receiver: candidate, value: result)
    }
}

/// Bridge for consumers that have already resolved a concrete receiver through
/// structural traversal. The identifier is resolved against that receiver's
/// actual type; it is never evaluated as Swift source.
public enum SBJMethodInvocation {
    public static func invoking(_ identifier: SBJMethodIdentifier, on receiver: Any, arguments: [Any]) throws -> SBJMethodInvocationResult<Any> {
        guard let owner = receiver as? any SBJMethodProviding else {
            throw SBJMethodInvocationError.unsupportedReceiver
        }
        return try invoke(identifier, on: owner, arguments: arguments, requiredEffect: nil)
    }

    /// Used by an already isolated root operation. Rechecks actual receiver
    /// metadata and the required stageable effect; callers own isolation and authorization.
    public static func invokingLocal(_ identifier: SBJMethodIdentifier, on receiver: Any, arguments: [Any],
                              requiredEffect: SBJStructuralMethodEffect) throws -> SBJMethodInvocationResult<Any> {
        guard let owner = receiver as? any SBJMethodProviding else { throw SBJMethodInvocationError.unsupportedReceiver }
        return try invoke(identifier, on: owner, arguments: arguments, requiredEffect: requiredEffect)
    }

    private static func invoke<Root: SBJMethodProviding>(_ identifier: SBJMethodIdentifier, on receiver: Root, arguments: [Any],
                                                        requiredEffect: SBJStructuralMethodEffect?) throws -> SBJMethodInvocationResult<Any> {
        guard let method = Root.methodMetadata(for: identifier) else { throw SBJMethodInvocationError.unknownMethod }
        if let requiredEffect, !requiredEffect.isStageable || method.definition.effect != requiredEffect {
            throw SBJStructuralExecutionError.methodNotStageable
        }
        let result = try method.invoking(on: receiver, arguments: arguments)
        return .init(receiver: result.receiver, value: result.value)
    }
}
