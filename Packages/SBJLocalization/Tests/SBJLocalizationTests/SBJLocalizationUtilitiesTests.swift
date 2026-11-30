import Foundation
import Testing
@testable import SBJLocalization

@Suite("Foundation utilities")
struct SBJLocalizationUtilitiesTests {
    @Test func dictionaryRenamePreservesOptionalNilValue() {
        var values: [String: Int?] = [:]
        values.updateValue(nil, forKey: "old")

        #expect(values.keys.contains("old"))
        let renamed = values.sbjReplaceKey("old", with: "new")
        #expect(renamed)
        #expect(!values.keys.contains("old"))
        #expect(values.keys.contains("new"))
        #expect(values["new"] != nil)
    }

    @Test func dictionaryUpdatePreservesOptionalNilEntry() {
        var values: [String: Int?] = ["key": 1]
        values.updateValue(nil, forKey: "key")

        #expect(values.keys.contains("key"))
        #expect(values["key"] != nil)
    }

    @Test func dictionaryRenameRejectsCollisionsAndPreservesValues() {
        var values = ["one": 1, "two": 2]
        let collisionRejected = !values.sbjReplaceKey("one", with: "two")
        #expect(collisionRejected)
        #expect(values == ["one": 1, "two": 2])

        let renameSucceeded = values.sbjReplaceKey("one", with: "three")
        #expect(renameSucceeded)
        #expect(values == ["three": 1, "two": 2])
    }

    @Test func collectionMutationHelpersHandleNoOpMissingAndCollisionCases() {
        var dictionary = ["one": 1, "two": 2]
        let sameKeySucceeded = dictionary.sbjReplaceKey("one", with: "one")
        #expect(sameKeySucceeded)
        let missingKeyRejected = !dictionary.sbjReplaceKey("missing", with: "three")
        #expect(missingKeyRejected)
        let keyCollisionRejected = !dictionary.sbjReplaceKey("one", with: "two")
        #expect(keyCollisionRejected)
        #expect(dictionary == ["one": 1, "two": 2])
    }

    @Test func publicCollectionMutationExtensionsRejectCollisions() {
        var dictionary = ["one": 1, "two": 2]
        let renameSucceeded = dictionary.sbjReplaceKey("one", with: "three")
        #expect(renameSucceeded)
        #expect(dictionary == ["three": 1, "two": 2])
        let dictionaryCollisionRejected = !dictionary.sbjReplaceKey("two", with: "three")
        #expect(dictionaryCollisionRejected)
        #expect(dictionary == ["three": 1, "two": 2])
    }
}

@Test func dictionaryKeyReplacementPreservesOptionalValueAndRejectsCollision() {
    var entries: [String: Int?] = ["old": nil, "occupied": 42]
    let collision = entries.sbjReplaceKey("old", with: "occupied")
    #expect(!collision)
    #expect(entries.keys.contains("old"))
    let renamed = entries.sbjReplaceKey("old", with: "new")
    #expect(renamed)
    #expect(!entries.keys.contains("old"))
    #expect(entries.keys.contains("new"))
    #expect(entries["new"]! == nil)
    #expect(entries["occupied"]! == 42)
    let missing = entries.sbjReplaceKey("missing", with: "new")
    #expect(!missing)
}
