import Network
import Foundation
import Observation

@MainActor
@Observable
public final class MDNSDevice: DeviceIdentifiable {
	public let service: String
	public nonisolated let id: UUID
	public let endpoint: NWEndpoint

	public nonisolated let names: DeviceNames
	public var advertisedName: String? { names.advertised }
	public var hardwareName: String? { names.hardware }
	public var reportedName: String? {
		get { names.reported }
		set { names.reported = newValue }
	}
	public var name: String {
		get { names.displayName }
		set { names.reported = newValue }
	}
	func updateAdvertisedName(_ value: String) { names.updateAdvertised(value) }
	public var advertisedData: String = ""

	public init(service: String, endpoint: NWEndpoint, name: String, hardwareName: String? = nil) {
		self.service = service
		id = UUID()
		self.endpoint = endpoint
		names = DeviceNames(hardware: hardwareName, advertised: name, fallback: service)
	}

	public convenience init(preview: String) {
		self.init(
			service: preview,
			endpoint: .service(name: preview, type: preview, domain: "", interface: nil),
			name: preview
		)
	}
}
