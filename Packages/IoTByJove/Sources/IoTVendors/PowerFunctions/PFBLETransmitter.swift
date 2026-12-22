import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

@MainActor
@SBJStructure(structuralEquivalence: false, hasContent: false)
public struct PFBLETransmitter: PFTransmitter {
	private let device: BLEDevice
	private let characteristic: DeviceAddress
	private let available: @MainActor () -> Bool

	public static let nomenclature = SBJNomenclature(title: "Power Functions relay command")
	private static let pfConnectionStateNomenclature = IoTNomenclature.iotConnection

	// The BLE device needs to transform power if using Int8 min/max:
	// 0 = float, 1...7 = fwd1...fwd7, 8 = brake, 9...15 = rev7...rev1.
	static let coast: Int8 = -128
	static let brake: Int8 = 0

	public init(
		device: BLEDevice,
		component: DeviceComponent = EmptyComponent(),
		category: DeviceCategory = EmptyCategory(),
		subCategory: DeviceSubcategory = EmptySubCategory(),
		available: @escaping @MainActor () -> Bool = { true }
	) {
		self.device = device
		self.available = available
		characteristic = .init(
			component: component,
			category: category,
			subCategory: subCategory
		)
		device.registerCharacteristicNomenclature(Self.nomenclature, for: characteristic)
	}

	public func transmit(cmd: PFCommand) {
		guard available() else { return }
		device.send(data: cmd.pack(), to: characteristic)
	}

	public var pfConnectionState: ConnectionState { available() ? device.connectionState : .disconnected() }
}
