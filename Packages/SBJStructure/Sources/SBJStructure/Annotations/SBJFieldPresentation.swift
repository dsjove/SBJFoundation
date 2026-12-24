import Foundation

/// Reusable, UI-independent configuration for presenting a model field.
public struct SBJFieldPresentationValue: Codable, Sendable, Equatable {
	public var autoExpand: Bool
	public var exclude: Bool
	public var atomic: Bool?

	public init(autoExpand: Bool = false, exclude: Bool = false, atomic: Bool? = nil) {
		self.autoExpand = autoExpand
		self.exclude = exclude
		self.atomic = atomic
	}
}

/// Configures field presentation without changing its data rules or validation.
@attached(peer)
public macro SBJFieldPresentation(
	autoExpand: Bool = false,
	exclude: Bool = false, atomic: Bool? = nil
) = #externalMacro(module: "SBJStructureMacros", type: "SBJFieldPresentationMacro")
