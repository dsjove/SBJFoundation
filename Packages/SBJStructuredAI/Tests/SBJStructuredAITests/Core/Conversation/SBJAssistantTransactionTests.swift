import Foundation
import SBJLocalization
import SBJStructure
import Testing
@testable import SBJStructuredAI

@SBJStructure
struct SBJTransactionFixture {
    @SBJInteger(range: 1...20)
    var level = 9
    let fixed = "Fixed"
}

@Suite("Assistant mutation transactions")
@MainActor
struct SBJAssistantTransactionTests {
    private typealias Transaction = SBJAssistantTransaction<SBJTransactionFixture>
    @MainActor
    private final class Host {
        var document: SBJAssistantDocument<SBJTransactionFixture>? = .init(id: "doc", revision: 1, content: .init(), isolation: .valueSemantic, allowsEditing: true)
        var calls = 0
        var candidate: SBJTransactionFixture?
        var failCommit = false
        func transaction() -> Transaction {
            Transaction(document: .init(read: { self.document }, commit: { model, expected in
                self.calls += 1
                #expect(expected.id == self.document?.id)
                #expect(expected.revision == self.document?.revision)
                self.candidate = model
                if self.failCommit { throw Transaction.Failure.invalidProposal }
                self.document = .init(id: expected.id, revision: expected.revision + 1, content: model, allowsEditing: true)
            }))
        }
    }
    private func location(_ name: String = "level") throws -> [String] {
        ["field:\(try #require(SBJTransactionFixture.sbjProperties.firstIndex { $0.sourceName == name }))"]
    }
    @discardableResult
    private func stage(_ transaction: Transaction, host: Host, value: Int = 12) throws -> SBJStructuralChangeSummary {
        try transaction.stage(document: #require(host.document), location: location(), replacement: value,
                              options: .all, encoding: SBJJSONSchemaStructuralEncoding())
    }

    @Test func approvalCommitsExactlyOnce() throws {
        let host = Host(), transaction = host.transaction()
        let summary = try stage(transaction, host: host)
        #expect(transaction.summary == summary)
        #expect(transaction.canApprove)
        #expect(host.document?.content.level == 9)
        #expect(host.calls == 0)
        var applied = 0
        transaction.approve { if case .applied = $0 { applied += 1 } }
        #expect(!transaction.isCommitting)
        #expect(transaction.summary == nil)
        #expect(host.candidate?.level == 12)
        #expect(applied == 1)
        transaction.approve { _ in Issue.record("Duplicate approval") }
        #expect(host.calls == 1)
        #expect(host.document?.content.level == 12)
        #expect(applied == 1)
        #expect(!transaction.isCommitting)
    }

    @Test func rejectsInvalidImmutableUnchangedAndDuplicateProposals() throws {
        let host = Host(), transaction = host.transaction()
        #expect(throws: (any Error).self) { try stage(transaction, host: host, value: 21) }
        #expect(throws: Transaction.Failure.self) { try stage(transaction, host: host, value: 9) }
        #expect(throws: (any Error).self) {
            try transaction.stage(document: #require(host.document), location: location("fixed"), replacement: "Other",
                                  options: .all, encoding: SBJJSONSchemaStructuralEncoding())
        }
        #expect(transaction.summary == nil)
        try stage(transaction, host: host)
        #expect(throws: Transaction.Failure.self) { try stage(transaction, host: host) }
        if case .rejected? = transaction.reject() {} else { Issue.record("Expected rejection") }
        #expect(transaction.summary == nil)
        #expect(host.calls == 0)
    }

    @Test func staleRevisionAndUnannouncedContentChangesCannotCommit() throws {
        for revision in [1, 2] {
            let host = Host(), transaction = host.transaction()
            try stage(transaction, host: host)
            var model = SBJTransactionFixture()
            model.level = 10
            host.document = .init(id: "doc", revision: revision, content: model, isolation: .valueSemantic, allowsEditing: true)
            #expect(!transaction.canApprove)
            var failed = false
            transaction.approve { if case .failed = $0 { failed = true } }
            #expect(failed)
            #expect(host.calls == 0)
            #expect(transaction.summary == nil)
        }
    }

    @Test func explicitReadOnlyAndEditingDenialCannotStage() throws {
        let host = Host()
        let readOnly = Transaction(document: .readOnly(read: { host.document }))
        #expect(throws: Transaction.Failure.self) { try stage(readOnly, host: host) }
        let transaction = host.transaction()
        try stage(transaction, host: host)
        host.document = .init(id: "doc", revision: 1, content: .init(), isolation: .valueSemantic, allowsEditing: false)
        #expect(transaction.synchronize())
        #expect(transaction.summary == nil)
        #expect(throws: Transaction.Failure.self) { try stage(transaction, host: host) }
        #expect(host.calls == 0)
    }

    @Test func commitFailureIsNotAnAppliedChange() throws {
        let host = Host(), transaction = host.transaction()
        try stage(transaction, host: host)
        host.failCommit = true
        var failed = false
        transaction.approve { if case .failed = $0 { failed = true } }
        #expect(failed)
        #expect(!transaction.isCommitting)
        #expect(transaction.summary == nil)
        #expect(host.document?.content.level == 9)
        try stage(transaction, host: host)
        transaction.discardPending()
        #expect(transaction.summary == nil)
    }
}
