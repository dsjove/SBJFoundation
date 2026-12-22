import SwiftUI
import IoTByJove
import SBJLocalization

@MainActor
public struct FacilityReportView: View {
	private let system: FacilitySystem
	private let context: FacilityViewContext
	private let closing: Bool
	private var entry: FacilityEntry { context.entry }

	public init(
		system: FacilitySystem,
		context: FacilityViewContext,
		closing: Bool
	) {
		self.system = system
		self.context = context
		self.closing = closing
	}

	public var body: some View {
		ScrollView { reportPane.padding(6) }
			.navigationTitle("Device Report")
			.disabled(closing)
	}

	private var reportPane: some View {
		VStack(alignment: .leading, spacing: 6) {
			if let device = entry.facility.bleDevice {
				DeviceIdentityView(device: device, names: entry.names)
			} else {
				Text(entry.name).font(.headline)
				Text(entry.connectionState.presentedValue)
			}
			if let presentation = entry.presentation {
				Divider()
				presentation.report(context)
			}
			if let status = system.report(selected: entry.id).status.devices.first(where: { $0.selected }) {
				OutputReportView(outputs: status.requestedOutputs, battery: status.battery)
			}
			if let device = entry.facility.bleDevice {
				Divider()
				CharacteristicInspector(device: device, showsIdentity: false)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
