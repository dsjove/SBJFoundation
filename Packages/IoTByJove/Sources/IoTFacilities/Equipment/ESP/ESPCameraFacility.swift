import Foundation
import IoTByJove
import IoTVendors
import Observation
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class ESPCameraFacility: FacilityStatusProviding {
	public let device: MDNSDevice
	public let camera: ESPCamera
	public var id: UUID { device.id }
	public var connectionState: ConnectionState { connection.state }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var name: String { names.displayName }
	public var names: DeviceNames { device.names }
	@SBJExclude public var icon: FacilityIcon { .esp }
	private var available = true

	@ObservationIgnored private var storedConnection: FacilityConnection?
	@SBJExclude public var connection: FacilityConnection {
		if let storedConnection { return storedConnection }
		let link = FacilityConnection(
			observing: { [weak self] in self?.available == true ? .connected : .disconnected() }
		)
		storedConnection = link
		return link
	}

	@ObservationIgnored private var storedLight: PowerChannel<HTTPRequestThrottler.RequestResult>?
	public var light: PowerChannel<HTTPRequestThrottler.RequestResult> {
		if let storedLight { return storedLight }
		let channel = PowerChannel<HTTPRequestThrottler.RequestResult>(
			nomenclature: .init(title: "Camera light"), role: .lighting,
			available: { [weak self] in self?.available == true },
			send: { [camera] percent, done in
				camera.setLight(ScaledTransformer<UInt8>(255).encode(percent / 100)) { result in
					Task { @MainActor in done(result) }
				}
			}
		)
		storedLight = channel
		return channel
	}

	public init(device: MDNSDevice, camera: ESPCamera) {
		self.device = device
		self.camera = camera
	}

	@SBJExclude public var deviceStatus: DeviceStatus {
		var status = DeviceStatus()
		status.setNames(names)
		status.service = device.service
		status.connection = connection.state.presentedValue
		status.requestedOutputs = [OutputStatus(light)]
		return status
	}

	@SBJExclude public func didRemove() { available = false }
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
			return [.init(ESPCameraFacility(device: device, camera: camera))]
		}
	}
}
