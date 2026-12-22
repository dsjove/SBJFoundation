/// Collect logical facilities in declaration order without registering or connecting them.
@MainActor
@resultBuilder
public enum FacilityBuilder {
	public static func buildExpression(_ facility: any Facility) -> [FacilityDefinition] { [.init(facility)] }
	public static func buildExpression(_ facilities: [any Facility]) -> [FacilityDefinition] { facilities.map { .init($0) } }
	public static func buildExpression(_ definition: FacilityDefinition) -> [FacilityDefinition] { [definition] }
	public static func buildExpression(_ definitions: [FacilityDefinition]) -> [FacilityDefinition] { definitions }
	public static func buildBlock(_ parts: [FacilityDefinition]...) -> [FacilityDefinition] { parts.flatMap { $0 } }
	public static func buildOptional(_ part: [FacilityDefinition]?) -> [FacilityDefinition] { part ?? [] }
	public static func buildEither(first: [FacilityDefinition]) -> [FacilityDefinition] { first }
	public static func buildEither(second: [FacilityDefinition]) -> [FacilityDefinition] { second }
	public static func buildArray(_ parts: [[FacilityDefinition]]) -> [FacilityDefinition] { parts.flatMap { $0 } }
}
