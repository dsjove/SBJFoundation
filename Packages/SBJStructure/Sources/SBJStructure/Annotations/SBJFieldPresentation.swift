import Foundation

/// Presentation consumers for which a declaration should not have a separate row.
public struct SBJPresentationExclusions: OptionSet, Codable, Sendable {
	public let rawValue: UInt
	public init(rawValue: UInt) { self.rawValue = rawValue }
	public static let editor = Self(rawValue: 1 << 0)
}

/// Reusable, UI-independent configuration for presenting a model field.
public struct SBJFieldPresentationValue: Codable, Sendable, Equatable {
	public var autoExpand: Bool
	/// Existing shared presentation exclusion (Editor and semantic discovery).
	public var exclude: Bool
	public var atomic: Bool?
	/// Optional for decoding older presentation metadata without this key.
	public var excludeFrom: SBJPresentationExclusions?

	public init(
		autoExpand: Bool = false,
		exclude: Bool = false,
		atomic: Bool? = nil,
		excludeFrom: SBJPresentationExclusions? = nil
	) {
		self.autoExpand = autoExpand
		self.exclude = exclude
		self.atomic = atomic
		self.excludeFrom = excludeFrom
	}

	public func isExcluded(from consumer: SBJPresentationExclusions) -> Bool {
		exclude || excludeFrom?.contains(consumer) == true
	}
}

/// Configures field presentation without changing its data rules or validation.
/// Consumer-specific exclusion does not remove the declaration or its access.
@attached(peer)
public macro SBJFieldPresentation(
	autoExpand: Bool = false,
	exclude: Bool = false,
	atomic: Bool? = nil,
	excludeFrom: SBJPresentationExclusions? = nil
) = #externalMacro(module: "SBJStructureMacros", type: "SBJFieldPresentationMacro")
