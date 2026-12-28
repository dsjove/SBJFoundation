import Foundation

/// A named, exact audit payload. Repeated observations retain their event and
/// provenance, but refer to the first recorded body rather than copying it.
struct SBJAuditContent: Equatable {
	let name: String
	let text: String
}

struct SBJAuditContentIndex {
	private struct Reference {
		let eventID: UUID
		let name: String
		let location: Int
		let length: Int
	}
	private var references: [String: Reference] = [:]

	func chatReferences(for contents: [SBJAuditContent]) -> [SBJAIAudit.ChatContentReference] {
		contents.compactMap { content in
			guard let reference = references[content.text] else { return nil }
			return .init(eventID: reference.eventID, location: reference.location, length: reference.length)
		}
	}

	mutating func render(
		_ summary: String,
		contents: [SBJAuditContent],
		eventID: UUID
	) -> String {
		var sections = summary.isEmpty ? [] : [summary]
		for content in contents {
			let heading = content.name.isEmpty ? "" : content.name + ":\n"
			if !content.text.isEmpty, let reference = references[content.text] {
				let name = reference.name.isEmpty ? "" : " (\(reference.name))"
				sections.append(heading + "See audit event \(reference.eventID.uuidString)" + name)
			} else {
				if !content.text.isEmpty {
					let prefixLength = sections.reduce(0) { $0 + $1.utf16.count + 2 } + heading.utf16.count
					references[content.text] = .init(eventID: eventID, name: content.name,
													location: prefixLength, length: content.text.utf16.count)
				}
				sections.append(heading + content.text)
			}
		}
		return sections.joined(separator: "\n\n")
	}
}
