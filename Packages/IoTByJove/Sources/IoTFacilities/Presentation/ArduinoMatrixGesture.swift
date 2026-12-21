import IoTVendors
import SBJLocalization

/// One continuous editing gesture in matrix-cell coordinates, independent of SwiftUI.
struct ArduinoMatrixGesture {
	enum Mode: Hashable {
		case draw
		case scroll
	}

	private var paint: Bool?
	private var previousCell: (row: Int, column: Int)?
	private var anchor: (column: Double, row: Double)?

	mutating func update(
		column: Double,
		row: Double,
		mode: Mode,
		wrap: Bool,
		matrix: inout ArduinoR4Matrix
	) {
		guard column.isFinite, row.isFinite else { return }
		switch mode {
		case .draw:
			guard column >= 0, column < Double(matrix.columns),
				row >= 0, row < Double(matrix.rows) else {
				previousCell = nil
				return
			}
			let cell = (row: Int(row), column: Int(column))
			let value = paint ?? !matrix[cell.row, cell.column]
			paint = value
			let start = previousCell ?? cell
			paintLine(from: start, to: cell, value: value, matrix: &matrix)
			previousCell = cell
		case .scroll:
			// Bound out-of-view coordinates before converting to integral offsets.
			let x = column.clamped(to: -Double(matrix.columns)...Double(matrix.columns * 2))
			let y = row.clamped(to: -Double(matrix.rows)...Double(matrix.rows * 2))
			guard let anchor else {
				self.anchor = (x, y)
				return
			}
			let dx = Int(x - anchor.column)
			let dy = Int(y - anchor.row)
			guard dx != 0 || dy != 0 else { return }
			if dx != 0 { matrix.scroll(true, dx, wrap ? nil : false) }
			if dy != 0 { matrix.scroll(false, dy, wrap ? nil : false) }
			// Preserve the fractional movement independently on both axes.
			self.anchor = (anchor.column + Double(dx), anchor.row + Double(dy))
		}
	}

	private func paintLine(
		from start: (row: Int, column: Int),
		to end: (row: Int, column: Int),
		value: Bool,
		matrix: inout ArduinoR4Matrix
	) {
		// Bresenham fills skipped cells during fast pointer motion.
		var x = start.column
		var y = start.row
		let dx = abs(end.column - x)
		let dy = -abs(end.row - y)
		let sx = x < end.column ? 1 : -1
		let sy = y < end.row ? 1 : -1
		var error = dx + dy
		while true {
			matrix[y, x] = value
			if x == end.column && y == end.row { break }
			let twice = 2 * error
			if twice >= dy { error += dy; x += sx }
			if twice <= dx { error += dx; y += sy }
		}
	}
}
