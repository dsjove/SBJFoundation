import Foundation
import SwiftUI
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization

extension FacilityRegistration where Service == BLEServiceIdentity, Device == BLEDevice {
	/// Application wiring and presentation, not a wire-protocol implementation.
	static func explorerCube(storage: ExplorerStorage) -> Self {
		let wiring: CircuitCubeWiring
		do {
			wiring = try CircuitCubeWiring([
				.init("motor", title: "Motor", role: .motor(idlePercent: 25), ports: [.a]),
				.init("lighting", title: "Lights", role: .lighting, ports: [.b, .c])
			])
		} catch { preconditionFailure("Invalid Cube wiring: \(error)") }
		let writeOnly = ProcessInfo.processInfo.arguments.contains("-CubeWriteOnlyPower")
		return BLEFacilityRegistration(CircuitCube.Service, hardwareName: "Circuit Cube") { device in
			CircuitCubeFacility(
				device: device,
				wiring: wiring,
				locations: storage.locations,
				delivery: writeOnly ? .writeOnly : .paced
			)
			.presented(controls: CircuitCubeControls.init) { facility, _ in
				RFIDLocationView(deviceID: facility.id, locations: storage.locations, didChange: storage.saveTags)
				if let session = facility.session {
					CircuitCubePortReportView(wiring: facility.wiring, outputs: session.outputs)
				}
			}
		}
	}
}
