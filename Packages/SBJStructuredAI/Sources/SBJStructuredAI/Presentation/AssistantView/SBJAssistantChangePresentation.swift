import Foundation

/// Display projection only. The original receipt remains the approval authority.
struct SBJAssistantChangePresentation {
    struct Group {
        let parent: String
        let memberAddress: String
        var rows: [Row]
    }

    struct Row {
        let name: String
        let change: SBJFieldChangeSummary
    }

    let groups: [Group]

    init(_ proposal: SBJStructuralChangeSummary) {
        var groups: [Group] = []
        for change in proposal.changes {
            var path = change.field
            var memberAddress = ""
            if path.hasSuffix("]"), let start = path.range(of: " [", options: .backwards) {
                let suffix = String(path[start.upperBound..<path.index(before: path.endIndex)])
                // Only recognize the receipt's explicit member-address notation.
                if suffix.components(separatedBy: " / ").allSatisfy({
                    $0.hasPrefix("key:") || $0.hasPrefix("item: ")
                }) {
                    memberAddress = suffix
                    path = String(path[..<start.lowerBound])
                }
            }
            let components = path.components(separatedBy: " / ")
            let parent = components.dropLast().joined(separator: " / ")
            let row = Row(name: components.last ?? path, change: change)
            // Keep receipt order, including interleaved groups and duplicate labels.
            if let last = groups.indices.last, groups[last].parent == parent,
               groups[last].memberAddress == memberAddress {
                groups[last].rows.append(row)
            } else {
                groups.append(.init(parent: parent, memberAddress: memberAddress, rows: [row]))
            }
        }
        self.groups = groups
    }

    /// Compact long decimal representations only. Never alter the receipt.
    /// An approximation is always explicitly marked and the exact text is available.
    static func displayValue(_ value: String) -> String {
        guard value.range(of: #"^-?[0-9]+\.[0-9]{5,}$"#, options: .regularExpression) != nil,
              value.filter({ $0.isNumber }).count <= 38,
              let number = Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")) else { return value }
        var original = number
        var rounded = Decimal()
        NSDecimalRound(&rounded, &original, 4, .plain)
        let exact = NSDecimalNumber(decimal: original).stringValue
        let compact = NSDecimalNumber(decimal: rounded).stringValue
        guard compact.count < value.count else { return value }
        return exact == compact ? compact : "≈" + compact
    }

    /// Suppress only an exact duplicate of the currently visible receipt, not
    /// generated explanations, method results, historical receipts or errors.
    static func messageText(_ message: SBJAssistantMessage, pending: SBJStructuralChangeSummary?) -> String {
        guard message.speaker == .assistant, let pending, !pending.changes.isEmpty else { return message.text }
        let introduction = "Review the proposed changes before applying them."
        let receipt = pending.changes.map { "\($0.field): \($0.oldValue) → \($0.proposedValue)" }.joined(separator: "\n")
        return message.text == introduction + "\n" + receipt ? introduction : message.text
    }
}
