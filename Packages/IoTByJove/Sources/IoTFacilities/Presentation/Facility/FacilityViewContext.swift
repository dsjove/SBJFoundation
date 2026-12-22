import Foundation
import IoTByJove
import SwiftUI

/// Host operations available to any selected facility view.
@MainActor
public struct FacilityViewContext {
	public let entry: FacilityEntry
	public let repository: FacilityRepository
	public let disconnect: () -> Void
	private let canRequest: () -> Bool

	public init(
		entry: FacilityEntry,
		repository: FacilityRepository,
		disconnect: @escaping () -> Void,
		canRequest: @escaping () -> Bool
	) {
		self.entry = entry
		self.repository = repository
		self.disconnect = disconnect
		self.canRequest = canRequest
	}

	public var isAvailable: Bool { canRequest() && entry.isActive && !entry.isRemoved && entry.facility.canOperate }

	/// Check host admission at the action, not only when a view is rendered.
	public func canWrite(_ address: DeviceAddress?, on device: BLEDevice? = nil) -> Bool {
		isAvailable && (device ?? entry.facility.bleDevice)?.canWrite(address) == true
	}

	public func binding<Outcome>(_ output: PowerChannel<Outcome>) -> Binding<Double> {
		Binding(get: { output.control }, set: { value in
			guard isAvailable else { return }
			_ = output.request(value)
		})
	}

	public func allOff() {
		guard isAvailable else { return }
		entry.fullStop()
	}
}
