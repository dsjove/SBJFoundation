import Foundation
import Testing
import SBJLocalization

struct UUIDBytesTests {
	private let bytes = Data([
		0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77,
		0x88, 0x99, 0xaa, 0xbb, 0xcc, 0xdd, 0xee, 0xff
	])

	@Test func preservesByteOrderForNonzeroStartIndex() throws {
		let framed = Data([0xff]) + bytes
		let payload = framed.dropFirst()
		let expected = try #require(UUID(uuidString: "00112233-4455-6677-8899-AABBCCDDEEFF"))
		#expect(UUID(sbjBytes: payload) == expected)
		#expect(UUID(sbjZeroPaddedBytes: payload) == expected)
	}

	@Test(arguments: [0, 1, 15, 17, 255])
	func exactConversionRejectsWrongLength(_ count: Int) {
		#expect(UUID(sbjBytes: Data(repeating: 1, count: count)) == nil)
	}

	@Test func padsAtTheEndAndTruncatesAfterSixteenBytes() throws {
		let expected = try #require(UUID(uuidString: "80FF0000-0000-0000-0000-000000000000"))
		#expect(UUID(sbjZeroPaddedBytes: Data()) == UUID.sbjZero)
		#expect(UUID(sbjZeroPaddedBytes: Data([0x80, 0xff])) == expected)
		#expect(UUID(sbjZeroPaddedBytes: Data([0x80, 0xff, 0])) == expected)
		let exact = try #require(UUID(sbjBytes: bytes))
		#expect(UUID(sbjZeroPaddedBytes: bytes + Data([0x42])) == exact)
	}
}
