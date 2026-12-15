import Foundation

/// A presentation-local cursor over submitted user prompts. The unfinished draft
/// is restored when navigating past the newest prompt. Editing a recalled prompt
/// starts a new navigation sequence rather than silently overwriting the edit.
struct SBJAssistantPromptHistory {
    private var index: Int?
    private var unfinished = ""
    private var recalled: String?

    private func activeIndex(draft: String, prompts: [String]) -> Int? {
        guard let index, prompts.indices.contains(index), recalled == draft,
              prompts[index] == draft else { return nil }
        return index
    }

    func canPrevious(draft: String, prompts: [String]) -> Bool {
        !prompts.isEmpty && (activeIndex(draft: draft, prompts: prompts).map { $0 > 0 } ?? true)
    }

    func canNext(draft: String, prompts: [String]) -> Bool {
        activeIndex(draft: draft, prompts: prompts) != nil
    }

    mutating func previous(draft: String, prompts: [String]) -> String? {
        guard canPrevious(draft: draft, prompts: prompts) else { return nil }
        let destination: Int
        if let current = activeIndex(draft: draft, prompts: prompts) {
            destination = current - 1
        } else {
            unfinished = draft
            destination = prompts.count - 1
        }
        index = destination
        recalled = prompts[destination]
        return recalled
    }

    mutating func next(draft: String, prompts: [String]) -> String? {
        guard let current = activeIndex(draft: draft, prompts: prompts) else { return nil }
        if current + 1 == prompts.count {
            let restored = unfinished
            self = .init()
            return restored
        }
        index = current + 1
        recalled = prompts[current + 1]
        return recalled
    }
}
