/// An explicitly selected domain scalar with a reversible Swift string value.
/// The representation is a value, not source code or a persistence format.
/// Conformance also supplies the Sendable guarantee required for prospective
/// assignment through an opened destination metatype.
public protocol SBJStructuralStringScalar: LosslessStringConvertible, Sendable {
	/// Compact, canonical grammar for constructing a literal of this type.
	/// Describe the complete value, including required separators and symbols.
	static var stringFormat: String { get }
}

extension SBJStructuralStringScalar {
	/// Export only a reconstruction from the value's own lossless description.
	/// The failable initializer is guaranteed for that description by the Swift contract.
	var sbjStringScalarExpression: String {
		"\(Self.self)(\(String(reflecting: description)))!"
	}
}
