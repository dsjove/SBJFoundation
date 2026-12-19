import Foundation
import IoTByJove
import SBJLocalization

@MainActor
public struct PFBLETransmitter: PFTransmitter {
	let device: BLEDevice
	let characteristic: DeviceAddress

	// The BLE device needs to transform power if using Int8 min/max:
	// 0 = float, 1...7 = fwd1...fwd7, 8 = brake, 9...15 = rev7...rev1.
	static let coast: Int8 = -128
	static let brake: Int8 = 0

	public init(
		device: BLEDevice,
		component: DeviceComponent = EmptyComponent(),
		category: DeviceCategory = EmptyCategory(),
		subCategory: DeviceSubcategory = EmptySubCategory()
	) {
		self.device = device
		characteristic = .init(
			component: component,
			category: category,
			subCategory: subCategory
		)
		device.registerCharacteristicNomenclature(.init(title: "Power Functions relay command"), for: characteristic)
	}

	public func transmit(cmd: PFCommand) {
		device.send(data: cmd.pack(), to: characteristic)
	}

	public var pfConnectionState: ConnectionState { device.connectionState }
}
