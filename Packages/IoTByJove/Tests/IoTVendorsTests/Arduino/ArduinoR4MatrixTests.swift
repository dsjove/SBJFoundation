import XCTest
import IoTByJove
import IoTVendors
import SBJStructure

final class ArduinoR4MatrixTests: XCTestCase {
	func testLosslessScalarRepresentationUsesCanonicalFrame() throws {
		let art = """
		..##........
		...##.......
		.#....###...
		.#....#.#...
		.##########.
		############
		..##....##..
		............
		"""
		let matrix = try XCTUnwrap(ArduinoR4Matrix(art))
		XCTAssertEqual(matrix.description, art)
		XCTAssertEqual(ArduinoR4Matrix(matrix.description), matrix)
		XCTAssertEqual(try ArduinoR4Matrix(unpack: matrix.pack()), matrix)
		XCTAssertTrue(SBJStructuralType.isAtomic(ArduinoR4Matrix.self))
		XCTAssertNil(ArduinoR4Matrix(art + "\n"))
		XCTAssertNil(ArduinoR4Matrix(art.replacingOccurrences(of: ".", with: "0")))
		XCTAssertNil(ArduinoR4Matrix(art.replacingOccurrences(of: "#", with: "X")))
		XCTAssertNil(ArduinoR4Matrix("train"))
		XCTAssertEqual(try SBJRuntimeConstruction.constructValue(ArduinoR4Matrix.self, fromLiteral: art) as? ArduinoR4Matrix, matrix)
	}

	func testPackAndUnpackRoundTrip() throws {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix[0, 11] = true
		matrix[7, 11] = true

		let packed = matrix.pack()
		XCTAssertEqual(packed.count, ArduinoR4Matrix.packedSize)
		XCTAssertEqual(try ArduinoR4Matrix(unpack: packed), matrix)
	}

	func testStructuralFrameMatchesPackedPixels() throws {
		var matrix = ArduinoR4Matrix()
		let before = matrix
		matrix[0, 0] = true
		matrix[7, 11] = true
		XCTAssertTrue(matrix.hasContent)
		XCTAssertTrue(before.hasContent)
		let field = try XCTUnwrap(ArduinoR4Matrix.propertyMetadata(for: \.grid))
		XCTAssertEqual(field.access, .readOnly)
		let pixels = try XCTUnwrap(field.value(in: matrix) as? [[Bool]])
		XCTAssertEqual(pixels.count, 8)
		XCTAssertTrue(pixels.allSatisfy { $0.count == 12 })
		XCTAssertTrue(pixels[0][0])
		XCTAssertTrue(pixels[7][11])
		XCTAssertFalse(matrix.sbjStructuralEquals(before))
		XCTAssertTrue(matrix.sbjStructuralEquals(try ArduinoR4Matrix(unpack: matrix.pack())))
		XCTAssertNoThrow(try matrix.invariant(at: .root))
	}

	func testStructuralFillEditsOnlyTheDetachedMatrix() throws {
		let original = ArduinoR4Matrix()
		let fill = try XCTUnwrap(ArduinoR4Matrix.sbjMethods.first { $0.definition.sourceName == "fill" })
		XCTAssertEqual(fill.definition.effect, .documentMutation)
		let updated = try fill.invoking(on: original, arguments: [ArduinoR4Matrix.FillStyle.on]).receiver
		XCTAssertEqual(updated.pack(), Data(repeating: 0xFF, count: 12))
		XCTAssertEqual(original.pack(), Data(repeating: 0, count: 12))
	}

	func testUnpackHonorsCursor() throws {
		var matrix = ArduinoR4Matrix()
		matrix[3, 4] = true
		let data = Data([0xaa, 0xbb]) + matrix.pack() + Data([0xcc])
		var cursor = 2
		let decoded = try ArduinoR4Matrix(unpack: data, &cursor)
		XCTAssertEqual(decoded, matrix)
		XCTAssertEqual(cursor, 2 + ArduinoR4Matrix.packedSize)
	}

	func testScrollWithFillHandlesNegativeAndOversizedDistances() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix.scroll(true, -1, false)
		XCTAssertFalse(matrix[0, 0])

		matrix.fill(.on)
		matrix.scroll(true, 100, false)
		for row in 0..<matrix.rows {
			for column in 0..<matrix.columns { XCTAssertFalse(matrix[row, column]) }
		}
	}

	func testScrollWithoutFillRotatesForOversizedDistance() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix.scroll(true, 13, nil)
		XCTAssertTrue(matrix[0, 1])
	}

	func testMonochromeBMPUsesNativePixelsAndRowPadding() {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix[7, 11] = true
		let bytes = Array(matrix.exportBMP())
		XCTAssertEqual(bytes.count, 94)
		XCTAssertEqual(Array(bytes.prefix(14)), [0x42, 0x4D, 94, 0, 0, 0, 0, 0, 0, 0, 62, 0, 0, 0])
		XCTAssertEqual(Array(bytes[14..<30]), [40, 0, 0, 0, 12, 0, 0, 0, 8, 0, 0, 0, 1, 0, 1, 0])
		XCTAssertEqual(Array(bytes[54..<62]), [0, 0, 0, 0, 255, 255, 255, 0])
		XCTAssertEqual(Array(bytes[62..<66]), [0, 0x10, 0, 0]) // Last display row first.
		XCTAssertEqual(Array(bytes[66..<90]), Array(repeating: 0, count: 24))
		XCTAssertEqual(Array(bytes[90..<94]), [0x80, 0, 0, 0])
	}

	func testASCIIArtDefaultRoundTripPreservesOrientationAndShape() throws {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix[7, 11] = true
		let art = matrix.exportASCIIArt()
		let rows = art.split(separator: "\n")
		XCTAssertEqual(rows.count, 8)
		XCTAssertTrue(rows.allSatisfy { $0.count == 12 })
		XCTAssertEqual(rows.first, "#...........")
		XCTAssertEqual(rows.last, "...........#")
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: art), matrix)
	}

	func testASCIIArtCustomCharactersAndPolarityInference() throws {
		var matrix = ArduinoR4Matrix()
		matrix[0, 0] = true
		matrix[4, 7] = true
		let custom = matrix.exportASCIIArt(on: "X", off: "o")
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: custom, on: "X"), matrix)
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: custom, on: "#"), matrix)
		let binary = matrix.exportASCIIArt(on: "1", off: "0")
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: binary, on: "#"), matrix)
		let spaced = matrix.exportASCIIArt(on: "X", off: " ")
		let windowsLines = spaced.replacingOccurrences(of: "\n", with: "\r\n") + "\r\n"
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: windowsLines, on: "#"), matrix)
	}

	func testASCIIArtUniformFramesAndInvalidInput() throws {
		var matrix = ArduinoR4Matrix()
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: matrix.exportASCIIArt(on: "#", off: "."), on: "#"), matrix)
		matrix.fill(.on)
		let lit = matrix.exportASCIIArt(on: "#", off: ".")
		XCTAssertEqual(try ArduinoR4Matrix(asciiArt: lit, on: "#"), matrix)
		for malformed in [String(lit.dropLast()), lit + "\n\n", String(lit.dropFirst(13))] {
			XCTAssertThrowsError(try ArduinoR4Matrix(asciiArt: malformed, on: "#")) {
				XCTAssertEqual($0 as? IoTSerializeError, .invalidDataLength)
			}
		}
		let threeSymbols = "X." + String(lit.dropFirst(2))
		XCTAssertThrowsError(try ArduinoR4Matrix(asciiArt: threeSymbols, on: "#")) {
			XCTAssertEqual($0 as? IoTSerializeError, .invalidRawValue)
		}
	}

	func testKnownPackedWordsAndExports() throws {
		let matrix = try ArduinoR4Matrix(packed: [0x80000000, 0x00000001, 0x12345678])
		XCTAssertEqual(matrix.exportSwift(name: "matrix"), "let matrix: [UInt32] = [0x80000000, 0x00000001, 0x12345678]\n")
		XCTAssertEqual(matrix.exportJSON(name: "matrix"), "\"matrix\" : [\"80000000\", \"00000001\", \"12345678\"]\n")
	}
}
