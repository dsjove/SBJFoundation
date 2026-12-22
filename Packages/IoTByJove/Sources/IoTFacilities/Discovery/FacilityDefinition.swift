/// One discoverable facility with optional presentation.
/// The original facility remains the runtime model.
@MainActor
public struct FacilityDefinition {
	public let facility: any Facility
	let presentation: FacilityPresentation?

	public init(_ facility: any Facility) {
		self.init(facility, presentation: nil)
	}

	init(_ facility: any Facility, presentation: FacilityPresentation?) {
		self.facility = facility
		self.presentation = presentation
	}
}
