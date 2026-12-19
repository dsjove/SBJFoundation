import Foundation
import IoTByJove
import IoTVendors
import Observation
import SBJLocalization

@MainActor
@Observable
public final class ESPCameraFacility: FacilityStatusProviding {
	public let device: MDNSDevice
	public let camera: ESPCamera
	public var id: UUID { device.id }
	public var names: DeviceNames { device.names }
	public var icon: FacilityIcon { .esp }
	private var available = true

	@ObservationIgnored public private(set) lazy var connection = FacilityConnection(
		observing: { [weak self] in self?.available == true ? .connected : .disconnected() }
	)

	@ObservationIgnored public private(set) lazy var light = PowerChannel<HTTPRequestThrottler.RequestResult>(
		nomenclature: .init(title: "Camera light"), role: .lighting,
		available: { [weak self] in self?.available == true },
		send: { [camera] percent, done in
			camera.setLight(ScaledTransformer<UInt8>(255).encode(percent / 100)) { result in
				Task { @MainActor in done(result) }
			}
		}
	)

	public init(device: MDNSDevice, camera: ESPCamera) {
		self.device = device
		self.camera = camera
	}

	public var deviceStatus: DeviceStatus {
		var status = DeviceStatus()
		status.setNames(names)
		status.service = device.service
		status.connection = connection.state.presentedValue
		status.requestedOutputs = [OutputStatus(light)]
		return status
	}

	public func didRemove() { available = false }
}

extension HTTPRequestThrottler.RequestResult: DeliveryDescribing {
	public var deliveryDescription: String {
		switch self {
		case .success: "HTTP response received"
		case .failure(let error): error.localizedDescription
		case .dropped: "Replaced"
		}
	}
}

public extension FacilityRegistration where Service == String, Device == MDNSDevice {
	static func espCamera(resolve: @escaping @MainActor (MDNSDevice) -> URL?) -> Self {
		Self(ESPCamera.service, hardwareName: "ESP Camera") { device in
			guard let url = resolve(device), let camera = ESPCamera(baseURL: url) else { return [] }
			return [ESPCameraFacility(device: device, camera: camera)]
		}
	}
}
