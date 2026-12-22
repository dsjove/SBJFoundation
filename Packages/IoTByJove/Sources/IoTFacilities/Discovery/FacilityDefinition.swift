/// One discoverable facility with optional presentation.
/// The original facility remains the runtime model.
@MainActor
public struct FacilityDefinition {
	public let facility: any Facility
	public let presentation: FacilityPresentation?

	public init(_ facility: any Facility, presentation: FacilityPresentation? = nil) {
		self.facility = facility
		self.presentation = presentation
	}
}
