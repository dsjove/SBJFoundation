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
		return BLEFacilityRegistration(CircuitCube.Service, hardwareName: "Circuit Cube") { device in
			CircuitCubeFacility(
				device: device,
				wiring: wiring
			)
			.presented { facility, context in
				CircuitCubeControls(facility: facility, context: context)
				if let record = storage.registry.record(for: context.entry.id), let tag = record.rfid {
					Text("RFID: \(tag.map { String(format: "%02X", $0) }.joined(separator: " "))").font(.caption.monospaced())
					let reports = context.repository.currentRFIDObservations(for: tag)
					if reports.isEmpty {
						Text("Location unknown").font(.caption).foregroundStyle(.secondary)
					} else {
						ForEach(Array(Set(reports.map { "\($0.location) · Reader \($0.sample.rfid.reader)" })).sorted(), id: \.self) { report in
							Text("Reported at: \(report)").font(.caption)
						}
					}
				} else {
					Text("No RFID registered").foregroundStyle(.secondary)
				}
				if let session = facility.session {
					CircuitCubePortReportView(wiring: facility.wiring, outputs: session.outputs)
				}
			}
		}
	}
}
