import Foundation
import IoTByJove
import SBJLocalization
import SBJStructure

private extension Array {
	mutating func shift(increment: Int, fill: Element?) {
		guard !isEmpty, increment != 0 else { return }

		if let fill {
			let distance = Int(Swift.min(increment.magnitude, UInt(count)))
			if distance == count {
				self = Array(repeating: fill, count: count)
			} else if increment > 0 {
				removeLast(distance)
				insert(contentsOf: Array(repeating: fill, count: distance), at: 0)
			} else {
				removeFirst(distance)
				append(contentsOf: Array(repeating: fill, count: distance))
			}
			return
		}

		let distance = Int(increment.magnitude % UInt(count))
		guard distance != 0 else { return }
		if increment > 0 {
			let moved = suffix(distance)
			removeLast(distance)
			insert(contentsOf: moved, at: 0)
		} else {
			let moved = prefix(distance)
			removeFirst(distance)
			append(contentsOf: moved)
		}
	}
}

@SBJStructure
public struct ArduinoR4Matrix: Equatable, Sendable, IoTSerializable {
	private static let columnCount = 12
	private static let rowCount = 8
	public let columns = ArduinoR4Matrix.columnCount
	public let rows = ArduinoR4Matrix.rowCount
	@SBJArray(minCount: ArduinoR4Matrix.rowCount, maxCount: ArduinoR4Matrix.rowCount)
	public private(set) var grid: [[Bool]]

	private static let columnsNomenclature = #SBJAutoNomenclature(summary: "Fixed horizontal pixel count.")
	private static let rowsNomenclature = #SBJAutoNomenclature(summary: "Fixed vertical pixel count.")
	private static let gridNomenclature = SBJNomenclature(title: "Pixels", summary: "Rows of binary LED values; a matrix value is a local draft until explicitly transmitted.")
	private static let fillNomenclature = #SBJAutoNomenclature(
		summary: "Change all pixels in this matrix draft.",
		children: ["style": .init(title: "Fill style", summary: "Turn off, turn on, toggle or randomize each pixel.")]
	)
	private static let flipNomenclature = #SBJAutoNomenclature(
		summary: "Mirror the matrix draft.",
		children: [
			"columns": .init(title: "Flip columns", summary: "Reverse each row horizontally."),
			"rows": .init(title: "Flip rows", summary: "Reverse the row order.")
		]
	)
	private static let scrollNomenclature = #SBJAutoNomenclature(
		summary: "Move pixels within the matrix draft.",
		children: [
			"columns": .init(title: "Horizontal", summary: "Select horizontal rather than vertical motion."),
			"increment": .init(title: "Offset", summary: "Signed pixel displacement."),
			"fill": .init(title: "Fill", summary: "Pixel state to fill newly exposed positions; absent preserves wrapping.")
		]
	)

	public static func methodEffect(for method: SBJMethodIdentifier) -> SBJStructuralMethodEffect {
		switch method.sourceName {
		case "fill", "flip", "scroll": .documentMutation
		default: .unspecified
		}
	}

	public init() {
		grid = Array(repeating: Array(repeating: false, count: columns), count: rows)
	}

	public subscript(r: Int, c: Int) -> Bool {
		get { grid[r][c] }
		set { grid[r][c] = newValue }
	}

	@SBJStructure
	public enum FillStyle: Sendable {
		case off
		case on
		case toggle
		case random
	}

	public mutating func fill(_ style: FillStyle = .off) {
		for r in grid.indices {
			for c in grid[r].indices {
				switch style {
				case .off: grid[r][c] = false
				case .on: grid[r][c] = true
				case .toggle: grid[r][c].toggle()
				case .random: grid[r][c] = Bool.random()
				}
			}
		}
	}

	public mutating func flip(_ columns: Bool = false, _ rows: Bool = false) {
		if columns {
			for r in grid.indices { grid[r].reverse() }
		}
		if rows { grid.reverse() }
	}

	public mutating func scroll(
		_ columns: Bool = true,
		_ increment: Int = 1,
		_ fill: Bool? = nil
	) {
		if columns {
			for r in grid.indices { grid[r].shift(increment: increment, fill: fill) }
		} else {
			let fillRow = fill.map { Array(repeating: $0, count: self.columns) }
			grid.shift(increment: increment, fill: fillRow)
		}
	}

	@SBJExclude
	public var packedSize: Int { Self.packedSize }
	public static var packedSize: Int { 12 }
	public static var packedCount: Int { 3 }

	private init(fetchChunk: (Int) throws -> UInt32) rethrows {
		var result = Array(repeating: Array(repeating: false, count: columns), count: rows)
		var r = 0
		var c = 0
		for i in 0..<Self.packedCount {
			let chunk = try fetchChunk(i)
			for bitCounter in 0..<32 {
				result[r][c] = ((chunk >> (31 - bitCounter)) & 1) != 0
				c += 1
				if c == columns {
					c = 0
					r += 1
				}
			}
		}
		grid = result
	}

	public init(unpack data: Data, _ cursor: inout Int) throws {
		guard cursor >= 0, cursor <= data.count, Self.packedSize <= data.count - cursor else {
			throw IoTSerializeError.invalidDataLength
		}
		var localCursor = cursor
		try self.init { _ in try UInt32(unpack: data, &localCursor) }
		cursor = localCursor
	}

	public init(packed: [UInt32]) throws {
		guard packed.count >= Self.packedCount else { throw IoTSerializeError.invalidDataLength }
		self.init { packed[$0] }
	}

	public init(packed: [String]) throws {
		guard packed.count >= Self.packedCount else { throw IoTSerializeError.invalidDataLength }
		let words: [UInt32] = try packed.prefix(Self.packedCount).map { hex in
			let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
			guard let value = UInt32(cleaned, radix: 16) else { throw IoTSerializeError.invalidRawValue }
			return value
		}
		self.init { words[$0] }
	}

	private var packedWords: [UInt32] {
		var words: [UInt32] = []
		words.reserveCapacity(Self.packedCount)
		var bitCounter = 0
		var chunk: UInt32 = 0
		for row in grid {
			for value in row {
				if value { chunk |= 1 << (31 - bitCounter) }
				bitCounter += 1
				if bitCounter == 32 {
					words.append(chunk)
					bitCounter = 0
					chunk = 0
				}
			}
		}
		return words
	}

	public func pack(into data: inout Data) {
		for word in packedWords { word.pack(into: &data) }
	}

	/// A native-size 1-bit BMP: black means off, white means on.
	/// BMP uses bottom-first rows padded to a four-byte boundary; the vendor
	/// frame and its wire codec retain their existing top-first order.
	public func exportBMP() -> Data {
		let stride = ((columns + 31) / 32) * 4
		let imageSize = stride * rows
		let offset = 14 + 40 + 8 // File header, BITMAPINFOHEADER, two palette entries.
		var data = Data([0x42, 0x4D])
		func appendLE<T: FixedWidthInteger>(_ value: T) {
			withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
		}
		appendLE(UInt32(offset + imageSize))
		appendLE(UInt32(0))
		appendLE(UInt32(offset))
		appendLE(UInt32(40))
		appendLE(Int32(columns))
		appendLE(Int32(rows))
		appendLE(UInt16(1)) // Color planes.
		appendLE(UInt16(1)) // Bits per pixel.
		appendLE(UInt32(0)) // BI_RGB, uncompressed.
		appendLE(UInt32(imageSize))
		appendLE(Int32(0)) // Horizontal pixels per meter, unspecified.
		appendLE(Int32(0)) // Vertical pixels per meter, unspecified.
		appendLE(UInt32(2))
		appendLE(UInt32(2))
		data.append(contentsOf: [0, 0, 0, 0, 255, 255, 255, 0])
		for row in (0..<rows).reversed() {
			var bytes = Array(repeating: UInt8(0), count: stride)
			for column in 0..<columns where self[row, column] {
				bytes[column / 8] |= UInt8(0x80 >> (column % 8))
			}
			data.append(contentsOf: bytes)
		}
		return data
	}

	/// A complete frame in display order, with one character per pixel.
	/// The two characters must be different and neither may be a newline.
	public func exportASCIIArt(on: Character = "#", off: Character = ".") -> String {
		precondition(on != off && !on.isNewline && !off.isNewline)
		return grid.map { row in String(row.map { $0 ? on : off }) }.joined(separator: "\n")
	}

	/// Imports a complete two-character frame. The supplied on character wins
	/// if present; otherwise recognize common background characters, or choose
	/// the first encountered character as on when neither polarity is known.
	/// A single trailing line ending is allowed; spaces remain pixels.
	public init(asciiArt: String, on: Character = "#") throws {
		self.init()
		var lines = asciiArt.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
		if lines.last?.isEmpty == true { lines.removeLast() }
		guard lines.count == rows, lines.allSatisfy({ $0.count == columns }) else {
			throw IoTSerializeError.invalidDataLength
		}
		let pixels = lines.flatMap { $0 }
		let symbols = Set(pixels)
		guard symbols.count <= 2, !on.isNewline else {
			throw IoTSerializeError.invalidRawValue
		}
		let inferredOn: Character?
		if symbols.contains(on) {
			inferredOn = on
		} else if let background = [Character("."), Character(" "), Character("0")].first(where: { symbols.contains($0) }) {
			inferredOn = pixels.first { $0 != background }
		} else {
			inferredOn = pixels.first
		}
		grid = lines.map { row in row.map { $0 == inferredOn } }
	}

	public func exportCPP(name: String) -> String {
		let elements = packedWords.map { "0x" + String(format: "%08xu", $0) }.joined(separator: ", ")
		return "const std::array<uint32_t, 3> \(name) = {\(elements)};\n"
	}

	public func exportSwift(name: String) -> String {
		let elements = packedWords.map { "0x" + String(format: "%08x", $0) }.joined(separator: ", ")
		return "let \(name): [UInt32] = [\(elements)]\n"
	}

	public func exportJSON(name: String) -> String {
		let elements = packedWords.map { "\"\(String(format: "%08x", $0))\"" }.joined(separator: ", ")
		return "\"\(name)\" : [\(elements)]\n"
	}
}

// Keep structural metadata for inspection and the editor. Semantic consumers
// see a single lossless string value, independently of the binary wire codec.
extension ArduinoR4Matrix: SBJStructuralStringScalar {
	public static let nomenclature = SBJNomenclature(
		title: "LED matrix",
		summary: "Monochrome LED image.",
		aliases: ["pixel image", "matrix", "frame"]
	)

	public static let stringFormat = "ASCII art: 8 lines of 12 characters each. # = lit, . = dark. Top row first. Separate rows with newlines. No other characters."

	public var description: String { exportASCIIArt() }

	public init?(_ description: String) {
		do {
			try self.init(asciiArt: description)
		} catch {
			return nil
		}
		guard exportASCIIArt() == description else { return nil }
	}
}
