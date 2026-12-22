import XCTest
import IoTVendors
@testable import IoTFacilities

final class ArduinoMatrixGestureTests: XCTestCase {
	func testFastDrawPaintsAllCellsAndDoesNotToggleOnRevisit() {
		var matrix = ArduinoR4Matrix()
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: 1.2, row: 2.2, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: 8.9, row: 2.2, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: 3.1, row: 2.2, mode: .draw, wrap: true, matrix: &matrix)
		for column in 0..<matrix.columns {
			XCTAssertEqual(matrix[2, column], (1...8).contains(column))
		}
		XCTAssertFalse(matrix[1, 3])
	}

	func testNewStrokeStartingOnLitPixelErases() {
		var matrix = ArduinoR4Matrix()
		matrix.fill(.on)
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: 0, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: 3, row: 3, mode: .draw, wrap: true, matrix: &matrix)
		for index in 0...3 { XCTAssertFalse(matrix[index, index]) }
		XCTAssertTrue(matrix[1, 0])
		XCTAssertTrue(matrix[7, 11])
	}

	func testOutsideDoesNotClampIntoEdgeOrBridgeAcrossOutside() {
		var matrix = ArduinoR4Matrix()
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: -0.2, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: 12, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: .infinity, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		XCTAssertEqual(matrix, ArduinoR4Matrix())
		stroke.update(column: 0, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: -1, row: 0, mode: .draw, wrap: true, matrix: &matrix)
		stroke.update(column: 0, row: 7, mode: .draw, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[0, 0])
		XCTAssertTrue(matrix[7, 0])
		XCTAssertFalse(matrix[3, 0])
	}

	func testScrollAccumulatesFractionalMovementOnBothAxes() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		var gesture = ArduinoMatrixGesture()
		gesture.update(column: 1.0, row: 1.0, mode: .scroll, wrap: true, matrix: &matrix)
		gesture.update(column: 1.6, row: 1.7, mode: .scroll, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[0, 0])
		gesture.update(column: 2.1, row: 3.1, mode: .scroll, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[2, 1])
		XCTAssertFalse(matrix[0, 0])
		gesture.update(column: 3.1, row: 4.1, mode: .scroll, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[3, 2])
		XCTAssertFalse(matrix[2, 1])
	}

	func testScrollWrapAndBlankFill() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		var wrap = ArduinoMatrixGesture()
		wrap.update(column: 2, row: 2, mode: .scroll, wrap: true, matrix: &matrix)
		wrap.update(column: 1, row: 1, mode: .scroll, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[7, 11])

		var blank = ArduinoMatrixGesture()
		blank.update(column: 2, row: 2, mode: .scroll, wrap: false, matrix: &matrix)
		blank.update(column: 3, row: 3, mode: .scroll, wrap: false, matrix: &matrix)
		XCTAssertEqual(matrix, ArduinoR4Matrix())
	}
}
