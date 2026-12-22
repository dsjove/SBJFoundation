import XCTest
import IoTVendors
import SBJStructure

final class ESPCameraTests: XCTestCase {
	func testRejectsUnusableOrigins() throws {
		for text in ["file:///tmp", "https://camera.local/path", "http://user@camera.local", "http://camera.local/?x=1"] {
			let url = try XCTUnwrap(URL(string: text))
			XCTAssertNil(ESPCamera(baseURL: url))
		}
	}

	func testEndpointMetadataIsReadOnlyAndDoesNotCapture() throws {
		let origin = try XCTUnwrap(URL(string: "http://camera.local:8080"))
		let camera = try XCTUnwrap(ESPCamera(baseURL: origin) { _ in
			XCTFail("Structural inspection must not issue a network request")
			return Data()
		})
		XCTAssertFalse((camera as Any) is any SBJStructuralComparable)
		XCTAssertFalse((camera as Any) is any HasContentCheckable)
		let endpoint = try XCTUnwrap(ESPCamera.propertyMetadata(for: \.captureURL))
		XCTAssertEqual(endpoint.access, .readOnly)
		XCTAssertEqual(endpoint.value(in: camera) as? URL, origin.appendingPathComponent("capture"))
		XCTAssertNoThrow(try camera.invariant(at: .root))
	}

	func testEndpointsAndManualCapture() async throws {
		let origin = try XCTUnwrap(URL(string: "http://camera.local:8080"))
		let camera = try XCTUnwrap(ESPCamera(baseURL: origin) { request in
			XCTAssertEqual(request.url?.absoluteString, "http://camera.local:8080/capture")
			return Data([1, 2])
		})
		XCTAssertEqual(camera.lightURL(0).absoluteString, "http://camera.local:8080/control?var=led_intensity&val=0")
		XCTAssertEqual(camera.lightURL(255).query, "var=led_intensity&val=255")
		let bytes = try await camera.capture()
		XCTAssertEqual(bytes, Data([1, 2]))
	}
}
