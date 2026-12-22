import Foundation
import IoTByJove
import IoTFacilities
import IoTVendors
import SBJLocalization
import SBJStructure

/// The station's physical capabilities, recreated for each connection.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct StationComponents {
	public let matrix: ArduinoDisplay
	public let rfid: BLERFIDProducer
	public let powerFunctions: PFBLETransmitter?
	public let docking: DockingFeedback
	@SBJExclude public var displayAndReader: DisplayAndReader { .init(matrix: matrix, rfid: rfid) }
	@SBJExclude public var powerAndDocking: PowerAndDocking { .init(powerFunctions: powerFunctions, docking: docking) }
}

/// Logical groupings are ordinary Swift types, not runtime role switches.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct DisplayAndReader {
	public let matrix: ArduinoDisplay
	public let rfid: BLERFIDProducer
}

@MainActor
@SBJStructure(structuralEquivalence: false)
public struct PowerAndDocking {
	public let powerFunctions: PFBLETransmitter?
	public let docking: DockingFeedback
}

@MainActor
extension StationComponents {
	static func session(
		device: BLEDevice,
		locations: RFIDLocations,
		powerFunctions: DeviceAddress? = nil
	) -> BLEComponentSession<Self> {
		let location = device.name
		return BLEComponentSession(device: device) { scope in
			StationComponents(
				matrix: scope.matrix(),
				rfid: scope.rfid(
					at: .init(component: JoveComponent.system, category: JoveCategory.address, channel: PropertyChannel.feedback),
					recordingIn: locations,
					location: location
				),
				powerFunctions: powerFunctions.map { scope.powerFunctions(at: $0) },
				docking: scope.docking(
					at: .init(component: JoveComponent.system, category: JoveCategory.power, channel: PropertyChannel.feedback),
					decode: DockingState.init(rawValue:)
				)
			)
		}
	}
}
