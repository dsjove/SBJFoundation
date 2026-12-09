/// Adds an owner-level presence requirement to an optional coded property.
/// An ordinary Optional requires no annotation. `elementName` names the wrapped member semantically.
@attached(peer)
public macro SBJOptional(required: Bool = true, elementName: (AnyKeyPath & Sendable)? = nil) = #externalMacro(
    module: "SBJStructureMacros",
    type: "SBJOptionalMacro"
)
