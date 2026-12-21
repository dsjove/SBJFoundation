import XCTest
import IoTByJove
import IoTVendors
import SBJLocalization

final class CircuitCubePresentationTests: XCTestCase {
	func testPortsKeepProtocolValuesSeparateFromLabels() {
		let ports: [CircuitCube.Port] = [.a, .b, .c]
		XCTAssertEqual(ports.map(\.rawValue), ["a", "b", "c"])
		XCTAssertEqual(ports.map(\.abbreviation), ["A", "B", "C"])
		XCTAssertEqual(ports.map(\.valueNomenclature), [CircuitCubeNomenclature.cubePortA, CircuitCubeNomenclature.cubePortB, CircuitCubeNomenclature.cubePortC])
		XCTAssertEqual(ports.compactMap(\.accessibilityValue), ports.map(\.presentedValue))
	}

	@MainActor
	func testServiceNameMatchesDeviceTitle() {
		XCTAssertEqual(CircuitCube.Service.presentedValue, CircuitCube.nomenclature.title)
		XCTAssertEqual(CircuitCube.Service.accessibilityValue, CircuitCube.Service.name)
	}
}
