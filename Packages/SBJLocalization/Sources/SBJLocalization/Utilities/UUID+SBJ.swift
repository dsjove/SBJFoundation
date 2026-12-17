import Foundation

public extension UUID {
    /// The all-zero UUID value, useful for sentinel checks and model invariants.
    static let sbjZero = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))

    /// Whether this UUID is the all-zero UUID.
    var sbjIsZero: Bool { self == .sbjZero }
}

public extension String {
    /// Parses a UUID from canonical, compact, or brace-wrapped text.
    ///
    /// Compact 32-character UUIDs are normalized by inserting the canonical
    /// hyphens before parsing.
    var sbjUUID: UUID? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "{}"))
        if let direct = UUID(uuidString: trimmed) { return direct }

        let compact = trimmed.replacingOccurrences(of: "-", with: "")
        guard compact.count == 32 else { return nil }
        let positions = Set([8, 12, 16, 20])
        var canonical = ""
        canonical.reserveCapacity(36)
        for (index, character) in compact.enumerated() {
            if positions.contains(index) { canonical.append("-") }
            canonical.append(character)
        }
        return UUID(uuidString: canonical)
    }
}

public extension UUID {
	/// Reads exactly 16 bytes in UUID display order, preserving all bits.
	init?(sbjBytes bytes: Data) {
		guard bytes.count == 16 else { return nil }
		self.init(sbjZeroPaddedBytes: bytes)
	}

	/// Keeps the first 16 bytes in order and fills missing trailing bytes with zeros.
	/// Distinct inputs can produce the same UUID. Use init(sbjBytes:) for exact input.
	init(sbjZeroPaddedBytes bytes: Data) {
		var b = Array(bytes.prefix(16))
		b.append(contentsOf: repeatElement(UInt8.zero, count: 16 - b.count))
		self.init(uuid: (
			b[0], b[1], b[2], b[3],
			b[4], b[5], b[6], b[7],
			b[8], b[9], b[10], b[11],
			b[12], b[13], b[14], b[15]
		))
	}
}
