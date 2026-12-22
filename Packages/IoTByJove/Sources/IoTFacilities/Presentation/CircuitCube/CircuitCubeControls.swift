import IoTByJove
import SwiftUI

@MainActor
public struct CircuitCubeControls: View {
	private let facility: CircuitCubeFacility
	private let context: FacilityViewContext

	public init(facility: CircuitCubeFacility, context: FacilityViewContext) {
		self.facility = facility
		self.context = context
	}

	public var body: some View {
		if let session = facility.session {
			PowerPanel(outputs: session.outputs, context: context, battery: session.battery)
		}
	}
}
