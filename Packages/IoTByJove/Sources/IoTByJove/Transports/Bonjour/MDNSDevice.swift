import Network
import Foundation
import Observation
import SBJStructure
import SBJLocalization

@MainActor
@Observable
@SBJStructure
public final class MDNSDevice: DeviceIdentifiable {
	public let service: String
	public nonisolated let id: UUID
	@SBJExclude
	@SBJExcludeFromStructuralEquivalence
	public let endpoint: NWEndpoint

	public nonisolated let names: DeviceNames

	public static let serviceNomenclature = #SBJAutoNomenclature(summary: "Bonjour service type used for discovery.")
	public static let namesNomenclature = SBJNomenclature(title: "Device names", summary: "Shared discovery, vendor and application identity.")

	/// Endpoint equality uses Network's typed identity rather than its presentation.
	public func sbjStructuralEquals(_ other: MDNSDevice) -> Bool {
		_sbjStructuralEquals(other) && endpoint == other.endpoint
	}

	@SBJExclude
	public var advertisedName: String? { names.advertised }
	@SBJExclude
	public var hardwareName: String? { names.hardware }
	@SBJExclude
	public var reportedName: String? {
		get { names.reported }
		set { names.reported = newValue }
	}
	@SBJExclude
	public var name: String {
		get { names.displayName }
		set { names.reported = newValue }
	}
	func updateAdvertisedName(_ value: String) { names.updateAdvertised(value) }
	@SBJExclude
	public internal(set) var advertisedData: String = ""

	public init(
		service: String,
		endpoint: NWEndpoint,
		name: String,
		hardwareName: String? = nil
	) {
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
