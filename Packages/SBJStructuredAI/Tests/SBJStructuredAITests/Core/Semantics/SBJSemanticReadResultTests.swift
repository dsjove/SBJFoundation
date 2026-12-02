import Foundation
import Testing
@testable import SBJStructuredAI

// Typed inspection conveniences used only by the semantic tests.
extension SBJSemanticReadResult {
    var readValue: SBJSemanticValue? {
        if case .value(let read) = self { return read.value }
        return nil
    }
    var state: State? {
        switch self {
        case .status(let state): return state
        case .value(let read): return read.state
        default: return nil
        }
    }
    var failure: String? {
        switch self {
        case .error(let message): return message
        case .memberRequired(let request): return request.reason
        default: return nil
        }
    }
    var metadata: SBJSemanticValue? {
        if case .description(let metadata) = self { return metadata }
        return nil
    }
    var memberRequest: MemberRequest? {
        if case .memberRequired(let request) = self { return request }
        return nil
    }
    var available: CollectionKeys? {
        switch self {
        case .keys(let keys): return keys
        case .memberRequired(let request): return request.available
        default: return nil
        }
    }
    var countValue: Int? {
        if case .count(let count) = self { return count.count }
        return nil
    }
    var memberCount: Int? {
        if case .count(let count) = self { return count.memberCount }
        return nil
    }
    var childrenPage: Children? {
        if case .children(let page) = self { return page }
        return nil
    }
}

@Suite("Native text tool results")
struct SBJSemanticReadResultTests {
    private func read(_ value: SBJSemanticValue, state: SBJSemanticReadResult.State? = nil) -> SBJSemanticReadResult {
        .value(.init(value: value, title: "Not transmitted", state: state, count: nil, memberCount: nil))
    }
    @Test func scalarValuesRemainExact() {
        #expect(read(.signed(24)).promptText == "value: 24")
        #expect(read(.unsigned(.max)).promptText == "value: 18446744073709551615")
        #expect(read(.decimal(Decimal(string: "1234567890.123456789")!)).promptText == "value: 1234567890.123456789")
        #expect(read(.bool(false)).promptText == "value: false")
        #expect(read(.text("42")).promptText == #"value: "42""#)
    }
    @Test func statesRemainDistinct() {
        #expect(read(.null, state: .unset).promptText == "status: unset")
        #expect(read(.array([]), state: .empty).promptText == "value: []\nstatus: empty")
        #expect(SBJSemanticReadResult.status(.inactive).promptText == "status: inactive")
        #expect(SBJSemanticReadResult.status(.missing).promptText == "status: missing")
        #expect(SBJSemanticReadResult.error("Invalid key").promptText == #"error: "Invalid key""#)
    }
    @Test func availableKeysAndNegotiation() {
        let keys = SBJSemanticReadResult.CollectionKeys(members: [.init(key: "Alpha", title: nil), .init(key: "@2", title: "Beta")], unaddressableCount: 0)
        let rendered = #"keys: ["Alpha",{"key": "@2", "title": "Beta"}]"#
        #expect(SBJSemanticReadResult.keys(keys).promptText == rendered)
        #expect(SBJSemanticReadResult.keys(.init(members: [], unaddressableCount: 0)).promptText == "keys: []")
        #expect(SBJSemanticReadResult.keys(.init(members: [], unaddressableCount: 2)).promptText == "keys: []\nunaddressable: 2")
        #expect(SBJSemanticReadResult.memberRequired(.init(action: .insert, keyPosition: 3, available: keys, reason: "Missing member")).promptText == "memberRequired: {action: insert, position: 3}\n" + rendered)
    }
    @Test func collectionStateOutput() {
        #expect(SBJSemanticReadResult.count(.init(title: "Items", count: 0, memberCount: nil, state: .empty)).promptText == "count: 0\nstatus: empty")
        #expect(SBJSemanticReadResult.count(.init(title: "Optional items", count: 1, memberCount: 3, state: nil)).promptText == "count: 1\nmemberCount: 3")
    }
    @Test func structuredData() {
        let data: SBJSemanticValue = .object(["b": .array([.null, .text("a\"b\\c\n")]), "a": .bool(true)])
        #expect(read(data).promptText == #"value: {"a": true, "b": [null,"a\"b\\c\n"]}"#)
    }
}
