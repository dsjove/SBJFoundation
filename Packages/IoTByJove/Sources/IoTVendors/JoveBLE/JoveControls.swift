import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// Component, category, subcategory and channel bytes used by the deployed controllers.
@SBJStructure
public enum JoveComponent: UInt8, DeviceComponent, Sendable {
	case system = 1, motor, lights, heart, motion, camera, display, sound
}

@SBJStructure
public enum JoveCategory: UInt8, DeviceCategory, Sendable {
	case address = 0, calibration, power, state, sensed
}

@MainActor
@SBJStructure(structuralEquivalence: false)
public final class JoveMotor {
	public let power: JoveRegister<Int8>
	public let calibration: JoveRegister<UInt8>
	public var hasContent: Bool { power.hasContent || calibration.hasContent }

	private static let powerNomenclature = SBJNomenclature(title: "Motor power", summary: "Signed encoded motor power.")
	private static let calibrationNomenclature = SBJNomenclature(title: "Motor idle calibration", summary: "Firmware-side idle threshold; independent of measured power.")

	public init(device: any BLECharacteristicAccess) {
		let drive = DeviceAddress(component: JoveComponent.motor, category: JoveCategory.power)
		let idle = DeviceAddress(component: JoveComponent.motor, category: JoveCategory.calibration)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "Motor power control"), for: drive.apply(channel: PropertyChannel.control))
			peripheral.registerCharacteristicNomenclature(.init(title: "Motor power feedback"), for: drive.apply(channel: PropertyChannel.feedback))
			peripheral.registerCharacteristicNomenclature(Self.calibrationNomenclature, for: idle)
		}
		power = .init(device: device, feedback: drive.apply(channel: PropertyChannel.feedback),
			control: drive.apply(channel: PropertyChannel.control))
		calibration = .init(device: device, feedback: idle, control: idle)
	}

	public func invalidate() {
		power.invalidate()
		calibration.invalidate()
	}
}

@MainActor
@SBJStructure(structuralEquivalence: false)
public final class JoveLighting {
	public let power: JoveRegister<UInt8>
	public let calibration: JoveRegister<UInt8>
	public let sensed: JoveRegister<UInt8>
	public var hasContent: Bool { power.hasContent || calibration.hasContent || sensed.hasContent }

	private static let powerNomenclature = SBJNomenclature(title: "Light power", summary: "Encoded light output.")
	private static let calibrationNomenclature = SBJNomenclature(title: "Light calibration")
	private static let sensedNomenclature = SBJNomenclature(title: "Light sensor", summary: "Independent received light measurement.")

	public init(device: any BLECharacteristicAccess) {
		let lights = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.power)
		let scale = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.calibration)
		let sensor = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.sensed, channel: PropertyChannel.feedback)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "Light power control"), for: lights.apply(channel: PropertyChannel.control))
			peripheral.registerCharacteristicNomenclature(.init(title: "Light power feedback"), for: lights.apply(channel: PropertyChannel.feedback))
			peripheral.registerCharacteristicNomenclature(Self.calibrationNomenclature, for: scale)
			peripheral.registerCharacteristicNomenclature(Self.sensedNomenclature, for: sensor)
		}
		power = .init(device: device, feedback: lights.apply(channel: PropertyChannel.feedback),
			control: lights.apply(channel: PropertyChannel.control))
		calibration = .init(device: device, feedback: scale, control: scale)
		sensed = .init(device: device, feedback: sensor)
	}

	public func invalidate() {
		power.invalidate()
		calibration.invalidate()
		sensed.invalidate()
	}
}
