import Foundation

public extension Encodable {
    /// Compares stable JSON representations. Encoding failures are propagated.
    func sbjEncodedIsDifferent(from other: Self) throws -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self) != encoder.encode(other)
    }
}

public extension Decodable where Self: Encodable {
    /// Reconstructs the Codable representation. The caller owns isolation guarantees.
    func sbjCodableCopy() throws -> Self {
        try JSONDecoder().decode(Self.self, from: JSONEncoder().encode(self))
    }
}
