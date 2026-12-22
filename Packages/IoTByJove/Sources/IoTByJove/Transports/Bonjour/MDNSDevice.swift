import Network
import Foundation
import Observation
import SBJStructure
import SBJLocalization

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class MDNSDevice: DeviceIdentifiable {
	public let service: String
	public nonisolated let id: UUID
	@SBJExclude

	public let endpoint: NWEndpoint

	public nonisolated let names: DeviceNames

	private static let serviceNomenclature = #SBJAutoNomenclature(summary: "Bonjour service type used for discovery.")
	private static let namesNomenclature = DeviceNames.nomenclature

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
