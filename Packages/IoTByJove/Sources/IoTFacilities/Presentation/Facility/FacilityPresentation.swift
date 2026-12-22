import SwiftUI

/// Type erasure occurs at the discovery boundary, after the developer selects
/// the views with the concrete facility model in scope.
@MainActor
public struct FacilityPresentation {
	public let controls: (FacilityViewContext) -> AnyView
	public let report: (FacilityViewContext) -> AnyView
}

public extension Facility {
	func presented<Controls: View, Report: View>(
		@ViewBuilder controls: @escaping (Self, FacilityViewContext) -> Controls,
		@ViewBuilder report: @escaping (Self, FacilityViewContext) -> Report
	) -> FacilityDefinition {
		FacilityDefinition(self, presentation: .init(
			controls: { AnyView(controls(self, $0)) },
			report: { AnyView(report(self, $0)) }
		))
	}

	func presented<Controls: View>(
		@ViewBuilder controls: @escaping (Self, FacilityViewContext) -> Controls
	) -> FacilityDefinition {
		presented(controls: controls, report: { _, _ in EmptyView() })
	}
}


public extension ComponentFacility {
	/// Present typed live members without repeating optional-session handling
	/// in every view. Both builders are evaluated only when members exist.
	func presentedComponents<Live, Controls: View, Report: View>(
		@ViewBuilder controls: @escaping (Live, FacilityViewContext) -> Controls,
		@ViewBuilder report: @escaping (Live, FacilityViewContext) -> Report
	) -> FacilityDefinition where Components == Live? {
		presented { facility, context in
			if let components = facility.components {
				controls(components, context).id(facility.componentGeneration)
			}
		} report: { facility, context in
			if let components = facility.components {
				report(components, context).id(facility.componentGeneration)
			}
		}
	}

	func presentedComponents<Live, Controls: View>(
		@ViewBuilder controls: @escaping (Live, FacilityViewContext) -> Controls
	) -> FacilityDefinition where Components == Live? {
		presentedComponents(controls: controls, report: { _, _ in EmptyView() })
	}
}
