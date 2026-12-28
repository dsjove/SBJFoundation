import Foundation

/// Display-only projection. The chronological journal retains the original
/// observed payload, exact argument bytes and resource-accounting evidence.
extension SBJAIAudit.Event {
	var formattedPayload: String {
		switch kind {
		case .actorRequest, .actorResponse, .encodedEvidence, .execution, .toolRequest,
			 .nativeRegistrationCandidate, .providerToolMetadata:
			break
		default: return payload
		}
		if let formatted = Self.prettyJSON(payload) { return formatted }
		// The audit's mixed diagnostic records place compact JSON on its own
		// line or after a label. Leave all other text and references intact.
		return payload.components(separatedBy: "\n").map { line in
			if let formatted = Self.prettyJSON(line) { return formatted }
			guard let colon = line.firstIndex(of: ":") else { return line }
			let start = line.index(after: colon)
			guard let formatted = Self.prettyJSON(String(line[start...])) else { return line }
			return String(line[...colon]) + "\n" + formatted
		}.joined(separator: "\n")
	}

	/// Validate with Foundation, then change only whitespace outside strings.
	/// A deserialization/reserialization round trip could change numeric
	/// precision, escapes or duplicate object keys in diagnostic evidence.
	private static func prettyJSON(_ text: String) -> String? {
		let json = text.trimmingCharacters(in: .whitespacesAndNewlines)
		guard json.hasPrefix("{") || json.hasPrefix("["),
			  (try? JSONSerialization.jsonObject(with: Data(json.utf8))) != nil else { return nil }
		var output: [UInt8] = []
		var depth = 0
		var inString = false
		var escaped = false
		var pendingIndent = false
		var previous: UInt8?
		func newLine() {
			output.append(10)
			output.append(contentsOf: repeatElement(UInt8(32), count: depth * 2))
		}
		for byte in json.utf8 {
			if inString {
				output.append(byte)
				if escaped { escaped = false }
				else if byte == 92 { escaped = true }
				else if byte == 34 { inString = false }
				continue
			}
			if byte == 32 || byte == 9 || byte == 10 || byte == 13 { continue }
			switch byte {
			case 93, 125: // ] or }
				depth -= 1
				if previous != (byte == 93 ? 91 : 123) { newLine() }
				pendingIndent = false
				output.append(byte)
			default:
				if pendingIndent {
					newLine()
					pendingIndent = false
				}
				output.append(byte)
				switch byte {
				case 91, 123: // [ or {
					depth += 1
					pendingIndent = true
				case 44: pendingIndent = true // comma
				case 58: output.append(32) // colon
				case 34: inString = true
				default: break
				}
			}
			previous = byte
		}
		return String(decoding: output, as: UTF8.self)
	}
}
