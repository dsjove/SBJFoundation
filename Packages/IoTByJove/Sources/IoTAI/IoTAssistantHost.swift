#if canImport(FoundationModels) && !os(tvOS) && !os(watchOS) && !arch(x86_64)
import IoTFacilities
import SBJStructure
import SBJStructuredAI

public extension BLEFacilityHost where Configuration: SBJStructured {
	/// The installation itself is the information source. No detached AI
	/// schema, commit or external command handler is supplied.
	@available(iOS 26.0, macOS 26.0, macCatalyst 26.0, visionOS 26.0, *)
	func informationSource() -> SBJAIHost<Configuration> {
		let source = FacilityDocument<Configuration> {
			guard self.isActive, !self.resettingScanner else { return nil }
			self.bindConnectionControls()
			let root = self.configuration
			return (root, root.repository)
		}
		return SBJAIHost(read: { source.read() }, transactionMode: .prospectiveAutomatic)
	}
}
#endif
