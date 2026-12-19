import Foundation
import IoTByJove
import SBJLocalization

/// Component, category, subcategory and channel bytes used by the deployed controllers.
public enum JoveComponent: UInt8, DeviceComponent, Sendable {
	case system = 1, motor, lights, heart, motion, camera, display, sound
}

public enum JoveCategory: UInt8, DeviceCategory, Sendable {
	case address = 0, calibration, power, state, sensed
}

@MainActor
public final class JoveMotor {
	public let power: JoveRegister<Int8>
	public let calibration: JoveRegister<UInt8>

	public init(device: any BLECharacteristicAccess) {
		let drive = DeviceAddress(component: JoveComponent.motor, category: JoveCategory.power)
		let idle = DeviceAddress(component: JoveComponent.motor, category: JoveCategory.calibration)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "Motor power control"), for: drive.apply(channel: PropertyChannel.control))
			peripheral.registerCharacteristicNomenclature(.init(title: "Motor power feedback"), for: drive.apply(channel: PropertyChannel.feedback))
			peripheral.registerCharacteristicNomenclature(.init(title: "Motor idle calibration"), for: idle)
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
public final class JoveLighting {
	public let power: JoveRegister<UInt8>
	public let calibration: JoveRegister<UInt8>
	public let sensed: JoveRegister<UInt8>

	public init(device: any BLECharacteristicAccess) {
		let lights = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.power)
		let scale = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.calibration)
		let sensor = DeviceAddress(component: JoveComponent.lights, category: JoveCategory.sensed, channel: PropertyChannel.feedback)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "Light power control"), for: lights.apply(channel: PropertyChannel.control))
			peripheral.registerCharacteristicNomenclature(.init(title: "Light power feedback"), for: lights.apply(channel: PropertyChannel.feedback))
			peripheral.registerCharacteristicNomenclature(.init(title: "Light calibration"), for: scale)
			peripheral.registerCharacteristicNomenclature(.init(title: "Light sensor"), for: sensor)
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
