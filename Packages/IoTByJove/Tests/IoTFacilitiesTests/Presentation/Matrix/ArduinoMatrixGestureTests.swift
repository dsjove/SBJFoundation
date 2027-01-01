import XCTest
import IoTVendors
@testable import IoTFacilities

final class ArduinoMatrixGestureTests: XCTestCase {
	func testSketchAndDrawShareGeometryButOnlyDrawTransmits() {
		XCTAssertFalse(ArduinoMatrixGesture.Mode.sketch.sendsLiveFrame)
		XCTAssertTrue(ArduinoMatrixGesture.Mode.draw.sendsLiveFrame)
		XCTAssertFalse(ArduinoMatrixGesture.Mode.move.sendsLiveFrame)
		var sketch = ArduinoR4Matrix()
		var draw = ArduinoR4Matrix()
		var sketchGesture = ArduinoMatrixGesture()
		var drawGesture = ArduinoMatrixGesture()
		for (column, row) in [(1.0, 1.0), (5.0, 3.0), (9.0, 6.0)] {
			sketchGesture.update(column: column, row: row, mode: .sketch, wrap: true, matrix: &sketch)
			drawGesture.update(column: column, row: row, mode: .draw, wrap: true, matrix: &draw)
		}
		XCTAssertEqual(sketch, draw)
	}

	func testFastSketchPaintsAllCellsAndDoesNotToggleOnRevisit() {
		var matrix = ArduinoR4Matrix()
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: 1.2, row: 2.2, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: 8.9, row: 2.2, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: 3.1, row: 2.2, mode: .sketch, wrap: true, matrix: &matrix)
		for column in 0..<matrix.columns {
			XCTAssertEqual(matrix[2, column], (1...8).contains(column))
		}
		XCTAssertFalse(matrix[1, 3])
	}

	func testNewStrokeStartingOnLitPixelErases() {
		var matrix = ArduinoR4Matrix()
		matrix.fill(.on)
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: 0, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: 3, row: 3, mode: .sketch, wrap: true, matrix: &matrix)
		for index in 0...3 { XCTAssertFalse(matrix[index, index]) }
		XCTAssertTrue(matrix[1, 0])
		XCTAssertTrue(matrix[7, 11])
	}

	func testOutsideDoesNotClampIntoEdgeOrBridgeAcrossOutside() {
		var matrix = ArduinoR4Matrix()
		var stroke = ArduinoMatrixGesture()
		stroke.update(column: -0.2, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: 12, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: .infinity, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		XCTAssertEqual(matrix, ArduinoR4Matrix())
		stroke.update(column: 0, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: -1, row: 0, mode: .sketch, wrap: true, matrix: &matrix)
		stroke.update(column: 0, row: 7, mode: .sketch, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[0, 0])
		XCTAssertTrue(matrix[7, 0])
		XCTAssertFalse(matrix[3, 0])
	}

	func testMoveAccumulatesFractionalMovementOnBothAxes() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		var gesture = ArduinoMatrixGesture()
		gesture.update(column: 1.0, row: 1.0, mode: .move, wrap: true, matrix: &matrix)
		gesture.update(column: 1.6, row: 1.7, mode: .move, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[0, 0])
		gesture.update(column: 2.1, row: 3.1, mode: .move, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[2, 1])
		XCTAssertFalse(matrix[0, 0])
		gesture.update(column: 3.1, row: 4.1, mode: .move, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[3, 2])
		XCTAssertFalse(matrix[2, 1])
	}

	func testMoveWrapAndBlankFill() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		var wrap = ArduinoMatrixGesture()
		wrap.update(column: 2, row: 2, mode: .move, wrap: true, matrix: &matrix)
		wrap.update(column: 1, row: 1, mode: .move, wrap: true, matrix: &matrix)
		XCTAssertTrue(matrix[7, 11])

		var blank = ArduinoMatrixGesture()
		blank.update(column: 2, row: 2, mode: .move, wrap: false, matrix: &matrix)
		blank.update(column: 3, row: 3, mode: .move, wrap: false, matrix: &matrix)
		XCTAssertEqual(matrix, ArduinoR4Matrix())
	}

	func testDirectionalPadMovesOnePixelInAllEightDirections() {
		for rows in -1...1 {
			for columns in -1...1 where rows != 0 || columns != 0 {
				var matrix = ArduinoR4Matrix()
				matrix[3, 5] = true
				matrix[4, 7] = true
				var expected = ArduinoR4Matrix()
				expected[3 + rows, 5 + columns] = true
				expected[4 + rows, 7 + columns] = true

				matrix.move(columns: columns, rows: rows, wrap: false)
				XCTAssertEqual(matrix, expected, "Shift (\(columns), \(rows))")
			}
		}
	}

	func testDiagonalPadWrapsOrClearsAcrossBothEdges() {
		for rows in [-1, 1] {
			for columns in [-1, 1] {
				var matrix = ArduinoR4Matrix()
				let edgeRow = rows < 0 ? 0 : matrix.rows - 1
				let edgeColumn = columns < 0 ? 0 : matrix.columns - 1
				matrix[edgeRow, edgeColumn] = true
				matrix[3, 5] = true

				var expected = ArduinoR4Matrix()
				expected[3 + rows, 5 + columns] = true
				var clipped = matrix
				clipped.move(columns: columns, rows: rows, wrap: false)
				XCTAssertEqual(clipped, expected)

				expected[matrix.rows - 1 - edgeRow, matrix.columns - 1 - edgeColumn] = true
				matrix.move(columns: columns, rows: rows, wrap: true)
				XCTAssertEqual(matrix, expected)
			}
		}
	}
}
