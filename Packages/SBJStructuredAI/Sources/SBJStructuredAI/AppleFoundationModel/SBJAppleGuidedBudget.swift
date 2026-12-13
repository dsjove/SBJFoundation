/// Apple guided preflight policy. The reserve is an estimate, not a measured
/// generation-schema cost. Keep it conservative until provider measurements
/// justify changing it. Requested generation must fit inside the reserve.
struct SBJAppleGuidedBudget {
    private let capacity: Int
    private let responseLimit: Int
    private let structured: Bool

    init(capacity: Int, responseLimit: Int, structured: Bool) {
        self.capacity = max(0, capacity)
        self.responseLimit = max(0, responseLimit)
        self.structured = structured
    }

    var reserve: Int {
        min(capacity, max(responseLimit, structured ? capacity / 2 : capacity / 4))
    }

    var inputLimit: Int { capacity - reserve }

    func fits(instructions: Int, prompt: Int) -> Bool {
        guard capacity > responseLimit, instructions >= 0, prompt >= 0,
              instructions <= inputLimit else { return false }
        return prompt <= inputLimit - instructions
    }
}
