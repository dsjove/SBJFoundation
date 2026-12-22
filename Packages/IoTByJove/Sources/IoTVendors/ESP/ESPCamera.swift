import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

/// Supply a resolved HTTP origin. A Bonjour instance name need not be a host name.
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class ESPCamera: Sendable {
	public static let service = "espcam"
	@SBJURL(allowed: [.network])
	public let captureURL: URL
	@SBJURL(allowed: [.network])
	public let controlURL: URL
	private let loader: HTTPRequestThrottler.Loader
	private let lights: HTTPRequestThrottler

	public static let captureURLNomenclature = SBJNomenclature(title: "Capture endpoint", summary: "Configured HTTP image endpoint; inspection does not request an image.")
	public static let controlURLNomenclature = SBJNomenclature(title: "Control endpoint", summary: "Configured HTTP command endpoint; not a credential or proof of device identity.")

	public init?(baseURL: URL, loader: HTTPRequestThrottler.Loader? = nil) {
		guard let origin = URLComponents(url: baseURL, resolvingAgainstBaseURL: true),
			let scheme = origin.scheme?.lowercased(), ["http", "https"].contains(scheme),
			let host = origin.host, !host.isEmpty, origin.user == nil, origin.password == nil,
			origin.query == nil, origin.fragment == nil, ["", "/"].contains(origin.path)
		else { return nil }
		captureURL = baseURL.appendingPathComponent("capture")
		controlURL = baseURL.appendingPathComponent("control")
		let fetch: HTTPRequestThrottler.Loader = loader ?? { request in
			let (bytes, response) = try await URLSession.shared.data(for: request)
			guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
			else { throw URLError(.badServerResponse) }
			return bytes
		}
		self.loader = fetch
		lights = HTTPRequestThrottler(loader: fetch)
	}

	public func capture() async throws -> Data {
		try await loader(URLRequest(url: captureURL, cachePolicy: .reloadIgnoringLocalCacheData))
	}

	public func lightURL(_ intensity: UInt8) -> URL {
		controlURL.appending(queryItems: [
			.init(name: "var", value: "led_intensity"),
			.init(name: "val", value: String(intensity))
		])
	}

	public func setLight(_ intensity: UInt8, completion: HTTPRequestThrottler.Completion? = nil) {
		let request = URLRequest(url: lightURL(intensity), cachePolicy: .reloadIgnoringLocalCacheData)
		lights.sendRequest(request: request, completion: completion)
	}
}
