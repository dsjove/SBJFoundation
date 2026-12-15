import Testing
@testable import SBJStructuredSemantics

@Suite("Structural key correspondence and weighting")
struct SBJPathMatchTests {
    private func match(_ keys: [String], _ path: [String]) throws -> SBJPathMatch {
        var work = 10_000
        return try #require(SBJPathMatcher(keys: keys).match(path: path, remainingWork: &work))
    }

    @Test func orderIsEvidenceNotARequirementAndDepthIsNeutral() throws {
        let exact = try match(["Creature", "Name"], ["Creature", "Name"])
        let deep = try match(["creature", "NAME"], ["Root", "Owners", "Creature", "Identity", "Name"])
        #expect(exact == deep)
        #expect(exact.weight == 1)
        let reversed = try match(["Name", "Creature"], ["Creature", "Identity", "Name"])
        #expect(reversed.matchedCount == 2)
        #expect(reversed.inversions == 1)
        #expect(reversed.unmatchedIndices.isEmpty)
        #expect(abs(reversed.weight - 0.8) < 0.000001)
        let partial = try match(["Creature", "Name", "Missing"], ["Creature", "Name"])
        #expect(partial.matchedCount == 2)
        #expect(partial.unmatchedIndices == [2])
    }

    @Test func repeatedOccurrencesChooseBestCorrespondenceWithoutDoubleCounting() throws {
        let nonGreedy = try match(["Spells", "Spellcasting", "Spells", "Name"],
            ["Spells", "Spells", "Spellcasting", "Spells", "Name"])
        #expect(nonGreedy.matchedCount == 4)
        #expect(nonGreedy.inversions == 0)
        #expect(nonGreedy.terminal)
        let repeated = try match(["A", "B", "A"], ["A", "B"])
        #expect(repeated.matchedCount == 2)
        #expect(repeated.unmatchedIndices == [2])
        #expect(repeated.inversions == 0)
        let terminal = try match(["A"], ["A", "Intermediate", "A"])
        #expect(terminal.matchedCount == 1 && terminal.terminal)
        #expect(terminal.weight == 1)
    }

    @Test func terminalAndCoverageAndNoLinguisticMatching() throws {
        let endpoint = try match(["Name"], ["Owner", "Name"])
        let descendant = try match(["Name"], ["Owner", "Name", "Value"])
        #expect(endpoint.weight > descendant.weight)
        let literal = try match(["Peble", "*", "", "00"], ["Pebble", "*", "", "0"])
        #expect(literal.matchedCount == 2)
        #expect(literal.unmatchedIndices == [0, 3])
        // Coverage must be a ranking tier, because a sufficiently ordered
        // partial match can have a higher scalar score than a reversed full match.
        let full = try match(["E", "D", "C", "B", "A"], ["A", "B", "C", "D", "E"])
        let partial = try match(["E", "D", "C", "B", "A"], ["E", "D", "C", "B"])
        #expect(full.matchedCount > partial.matchedCount)
        #expect(full.weight < partial.weight)
    }

    @Test func boundedCorrespondenceSearchNeverReturnsAnUnprovenScore() {
        let matcher = SBJPathMatcher(keys: ["A", "B", "A"])
        var work = 1
        #expect(matcher.match(path: ["A", "A", "B", "A"], remainingWork: &work) == nil)
    }
}
