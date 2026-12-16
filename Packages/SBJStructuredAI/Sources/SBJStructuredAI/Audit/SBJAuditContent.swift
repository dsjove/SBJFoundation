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
    }
    private var references: [String: Reference] = [:]

    mutating func render(_ summary: String, contents: [SBJAuditContent], eventID: UUID) -> String {
        var sections = summary.isEmpty ? [] : [summary]
        for content in contents {
            let heading = content.name.isEmpty ? "" : content.name + ":\n"
            if !content.text.isEmpty, let reference = references[content.text] {
                let name = reference.name.isEmpty ? "" : " (\(reference.name))"
                sections.append(heading + "See audit event \(reference.eventID.uuidString)" + name)
            } else {
                if !content.text.isEmpty {
                    references[content.text] = .init(eventID: eventID, name: content.name)
                }
                sections.append(heading + content.text)
            }
        }
        return sections.joined(separator: "\n\n")
    }
}
