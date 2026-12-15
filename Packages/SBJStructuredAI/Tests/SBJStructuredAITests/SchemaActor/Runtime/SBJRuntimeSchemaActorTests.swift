#if DEBUG
import SBJStructuredSemantics
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
@Suite("Runtime Information Source")
struct SBJRuntimeSchemaActorTests {
    @MainActor
    private final class Document {
        var content = SBJStructureSampleModel()
        var revision = 1
        var available = true
        var readCount = 0
        var commitCount = 0
        var permitsCalculations = true
        var allowsEditing = false

        func read() -> SBJStructuralDocument<SBJStructureSampleModel>? {
            readCount += 1
            guard available else { return nil }
            return .init(id: "recipe", revision: revision, content: content,
                         isolation: .valueSemantic, allowsEditing: allowsEditing)
        }
    }

    private let document = Document()
    private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
    private let all = SBJSchemaPageRequest(offset: 0, limit: 100)
    private enum Failure: Error { case unexpectedResponse }

    private func makeActor() -> SBJRuntimeSchemaActor<SBJStructureSampleModel> {
        let document = self.document
        let host = SBJAIHost(read: { document.read() }, commit: { _, _ in document.commitCount += 1 },
                             authorizeMethod: { _, effect in document.permitsCalculations && effect == .calculation })
        return .init(source: source, host: host)
    }

    private func selection(_ path: SBJDeclarationPath, members: [SBJMemberSelection] = []) -> SBJStructuralSelection {
        .declaration(.path(path), members: members)
    }

    private func read(_ actor: SBJRuntimeSchemaActor<SBJStructureSampleModel>, _ selection: SBJStructuralSelection,
                      projection: SBJReadProjection = .value, page: SBJSchemaPageRequest? = nil) throws -> SBJSchemaPage<SBJReadEvidence> {
        guard case .read(let result) = actor.respond(to: .read(.init(selection: selection, projection: projection, page: page ?? all))) else {
            throw Failure.unexpectedResponse
        }
        return result
    }

    private func value(_ evidence: SBJReadEvidence) throws -> SBJSchemaValue {
        guard case .value(let result) = evidence.content else { throw Failure.unexpectedResponse }
        return result
    }

    private func references(_ actor: SBJRuntimeSchemaActor<SBJStructureSampleModel>, _ selection: SBJStructuralSelection) throws -> [SBJResolvedReference] {
        guard case .selection(.resolved(let result)) = actor.respond(to: .selection(.resolve(selection, page: all))) else {
            throw Failure.unexpectedResponse
        }
        return result.elements
    }

    private func address(_ actor: SBJRuntimeSchemaActor<SBJStructureSampleModel>, path: SBJDeclarationPath,
                         members: [SBJMemberSelection] = []) throws -> SBJInstanceAddress {
        try #require(try references(actor, selection(path, members: members)).only).address
    }

    private func editingActor(policy: SBJStructuralMutationAuthorization = .review, rejectCommit: Bool = false) -> SBJRuntimeSchemaActor<SBJStructureSampleModel> {
        let document = self.document
        document.allowsEditing = true
        let host = SBJAIHost(read: { document.read() }, commit: { candidate, expected in
            guard !rejectCommit, expected.revision == document.revision else { throw Failure.unexpectedResponse }
            document.content = candidate
            document.revision += 1
            document.commitCount += 1
        }, authorizeMethod: { _, effect in effect == .documentMutation }, mutationAuthorization: { _ in policy })
        return .init(source: source, host: host)
    }

    @Test func synchronizationInvalidatesIssuedReferencesAndCandidates() throws {
        let actor = editingActor()
        let refs = try references(actor, selection([.property("servings")]))
        let target = try #require(refs.first)
        guard case .execution(.proposal(let proposal)) = actor.respond(to: .execute(.value(target.address, .increase(.signed(1))))) else { throw Failure.unexpectedResponse }
        actor.invalidateRuntime()
        #expect(actor.pendingReview == nil)
        #expect(throws: (any Error).self) { try actor.resolveReview(proposal.id, decision: .approve) }
        guard case .failure(.staleReference) = actor.respond(to: .selection(.revalidate(target))) else { throw Failure.unexpectedResponse }
        #expect(document.commitCount == 0)
    }

    @Test func externalCommandRequiresExactAuthorizationAndRejectsStaleReview() throws {
        let document = self.document
        var dispatches = 0
        let handler = SBJAICommandHandler(resolve: { _ in .init(id: "simulated-printer", title: "Simulated printer") },
            validate: { request in
                let args = try JSONDecoder().decode([Int].self, from: request.selection.arguments)
                guard args.count == 1, (1...5).contains(args[0]) else { throw Failure.unexpectedResponse }
            }, authorize: { _ in true }, dispatch: { _, completion in
                dispatches += 1
                completion(.executed("Simulated print accepted"))
            })
        let host = SBJAIHost(read: { document.read() }, authorizeMethod: { _, effect in effect == .externalCommand }, commands: handler)
        let actor = SBJRuntimeSchemaActor(source: source, host: host)
        let method = try #require(source.catalog.methods(at: []).first { $0.definition.sourceName == "requestRecipePrint" })
        let root = try address(actor, path: [])
        let request = SBJSchemaRequest.execute(.method(.init(receiver: root, method: method.definition.identifier, arguments: [.signed(2)], intent: .command)))
        guard case .execution(.proposal(let rejected)) = actor.respond(to: request) else { throw Failure.unexpectedResponse }
        _ = try actor.resolveReview(rejected.id, decision: .reject)
        #expect(dispatches == 0)
        guard case .execution(.proposal(let stale)) = actor.respond(to: request) else { throw Failure.unexpectedResponse }
        document.revision += 1
        #expect(throws: (any Error).self) { try actor.resolveReview(stale.id, decision: .approve) }
        #expect(dispatches == 0)
        let current = try address(actor, path: [])
        let currentRequest = SBJSchemaRequest.execute(.method(.init(receiver: current, method: method.definition.identifier, arguments: [.signed(2)], intent: .command)))
        guard case .execution(.proposal(let approved)) = actor.respond(to: currentRequest) else { throw Failure.unexpectedResponse }
        let receipt = try actor.resolveReview(approved.id, decision: .approve)
        guard case .acknowledged(.executed) = receipt.disposition else { throw Failure.unexpectedResponse }
        #expect(dispatches == 1)
        #expect(throws: (any Error).self) { try actor.resolveReview(approved.id, decision: .approve) }
        #expect(document.commitCount == 0)
    }

    @Test func candidateReviewAndDuplicateApproval() throws {
        let actor = editingActor()
        let target = try address(actor, path: [.property("servings")])
        guard case .execution(.proposal(let proposal)) = actor.respond(to: .execute(.value(target, .increase(.signed(2))))) else { throw Failure.unexpectedResponse }
        #expect(document.content.servings == 4)
        let receipt = try actor.resolveReview(proposal.id, decision: .approve)
        guard case .committed = receipt.disposition else { throw Failure.unexpectedResponse }
        #expect(document.content.servings == 6)
        #expect(document.commitCount == 1)
        #expect(throws: (any Error).self) { try actor.resolveReview(proposal.id, decision: .approve) }
        #expect(document.commitCount == 1)
    }

    @Test func invalidCompoundTransactionNeverCommits() throws {
        let actor = editingActor(policy: .automatic)
        let servings = try address(actor, path: [.property("servings")])
        let time = try address(actor, path: [.property("preparationMinutes")])
        guard case .failure = actor.respond(to: .execute(.transaction([.value(time, .assign(.signed(30))), .value(servings, .assign(.signed(100)))]))) else { throw Failure.unexpectedResponse }
        #expect(document.content.servings == 4)
        #expect(document.content.preparationMinutes == 20)
        #expect(document.commitCount == 0)
    }

    @Test func rejectStaleAndHostDeniedCandidates() throws {
        let actor = editingActor()
        let target = try address(actor, path: [.property("servings")])
        guard case .execution(.proposal(let proposal)) = actor.respond(to: .execute(.value(target, .assign(.signed(8))))) else { throw Failure.unexpectedResponse }
        let rejected = try actor.resolveReview(proposal.id, decision: .reject)
        guard case .rejected = rejected.disposition else { throw Failure.unexpectedResponse }
        guard case .execution(.proposal(let stale)) = actor.respond(to: .execute(.value(target, .assign(.signed(8))))) else { throw Failure.unexpectedResponse }
        document.revision += 1
        #expect(throws: (any Error).self) { try actor.resolveReview(stale.id, decision: .approve) }
        let denying = editingActor(rejectCommit: true)
        let current = try address(denying, path: [.property("servings")])
        guard case .execution(.proposal(let denied)) = denying.respond(to: .execute(.value(current, .assign(.signed(8))))) else { throw Failure.unexpectedResponse }
        #expect(throws: (any Error).self) { try denying.resolveReview(denied.id, decision: .approve) }
        #expect(document.content.servings == 4)
        #expect(document.commitCount == 0)
    }

    @Test func automaticCollectionAndOptionalMutation() throws {
        let actor = editingActor(policy: .automatic)
        let tags = try address(actor, path: [.property("tags")])
        let note = try address(actor, path: [.property("optionalChefNote")])
        guard case .execution(.receipt(let receipt)) = actor.respond(to: .execute(.transaction([.collection(tags, .insertMember(.value(.text("Test")))), .collection(note, .setOptional(.value(.text("Ready"))))]))) else { throw Failure.unexpectedResponse }
        guard case .committed = receipt.disposition else { throw Failure.unexpectedResponse }
        #expect(document.content.tags.contains("Test"))
        #expect(document.content.optionalChefNote == "Ready")
        #expect(document.commitCount == 1)
    }

    @Test func disjointMemberOperationCanFollowScalarEdit() throws {
        let actor = editingActor(policy: .automatic)
        let servings = try address(actor, path: [.property("servings")])
        let tags = try address(actor, path: [.property("tags")])
        let members = try references(actor, selection([.property("tags"), .member], members: [.init(stepIndex: 1, selector: .all)]))
        let identity = try #require(members.first?.address.identityPath.last)
        guard case .execution(.receipt(let receipt)) = actor.respond(to: .execute(.transaction([
            .value(servings, .increase(.signed(1))), .collection(tags, .removeMember(.identity(identity)))
        ]))) else { throw Failure.unexpectedResponse }
        guard case .committed = receipt.disposition else { throw Failure.unexpectedResponse }
        #expect(document.content.servings == 5)
        #expect(document.content.tags.count == 2)
        #expect(document.commitCount == 1)
    }

    @Test func changedCollectionRejectsOldMemberSelectionAtomically() throws {
        let actor = editingActor(policy: .automatic)
        let tags = try address(actor, path: [.property("tags")])
        let members = try references(actor, selection([.property("tags"), .member], members: [.init(stepIndex: 1, selector: .all)]))
        let identity = try #require(members.first?.address.identityPath.last)
        guard case .failure = actor.respond(to: .execute(.transaction([
            .collection(tags, .clear), .collection(tags, .removeMember(.identity(identity)))
        ]))) else { throw Failure.unexpectedResponse }
        #expect(document.content.tags.count == 3)
        #expect(document.commitCount == 0)
    }

    @Test func mutationMethodProducesIndirectChanges() throws {
        let actor = editingActor()
        let root = try address(actor, path: [])
        let method = try #require(source.catalog.methods(at: []).first { $0.definition.sourceName == "scaleRecipe" })
        guard case .execution(.proposal(let proposal)) = actor.respond(to: .execute(.method(.init(receiver: root, method: method.definition.identifier, arguments: [.signed(8)], intent: .propose)))) else { throw Failure.unexpectedResponse }
        guard case .document(let changes) = proposal.content else { throw Failure.unexpectedResponse }
        #expect(changes.count > 1)
        #expect(document.content.servings == 4)
        _ = try actor.resolveReview(proposal.id, decision: .approve)
        #expect(document.content.servings == 8)
    }

    @Test func staticRequestsDoNotTouchTheDocumentAndTypeOnlyRejectsRuntime() throws {
        let actor = makeActor()
        guard case .discovery(.declarations) = actor.respond(to: .discovery(.roots(all))) else { throw Failure.unexpectedResponse }
        #expect(document.readCount == 0)
        let typeOnly = SBJRuntimeSchemaActor(source: source, host: SBJAIHost(type: SBJStructureSampleModel.self))
        let request = SBJSchemaRequest.read(.init(selection: selection([.property("servings")]), projection: .value, page: all))
        guard case .failure(.unsupportedOperation) = typeOnly.respond(to: request) else { throw Failure.unexpectedResponse }
        document.available = false
        guard case .failure(.unavailable) = actor.respond(to: request) else { throw Failure.unexpectedResponse }
        document.available = true
        #expect(try value(try #require(read(actor, selection([.property("servings")])).elements.only)) == .signed(4))
    }

    @Test func capabilitySelectionRespectsHostModeAndAvailability() {
        let all: SBJAIInstructions.Capabilities = [.staticDiscovery, .runtimeSelection, .runtimeReads, .calculations, .mutations, .commands]
        let document = self.document
        let live = SBJAIHost(read: { document.read() })
        #expect(SBJConnectedCapabilities(host: live, connected: []).available.isEmpty)
        #expect(document.readCount == 0)
        #expect(SBJConnectedCapabilities(host: SBJAIHost(type: SBJStructureSampleModel.self), connected: all).available == [.staticDiscovery])
        #expect(SBJConnectedCapabilities(host: SBJAIHost<Void>(), connected: all).available.isEmpty)
        #expect(SBJConnectedCapabilities(host: live, connected: all).available == [.staticDiscovery, .runtimeSelection, .runtimeReads, .calculations])
        document.available = false
        #expect(SBJConnectedCapabilities(host: live, connected: all).available == [.staticDiscovery])
    }

    @Test func readOnlyConveniencePermitsReadsButNoExecution() throws {
        let document = self.document
        let host = SBJAIHost(read: {
            .init(id: "recipe", revision: document.revision, content: document.content)
        })
        let actor = SBJRuntimeSchemaActor(source: source, host: host)
        let servings = selection([.property("servings")])
        #expect(try value(try #require(read(actor, servings).elements.only)) == .signed(4))
        let target = try address(actor, path: [.property("servings")])
        guard case .failure(.unauthorized) = actor.respond(to: .execute(.value(target, .assign(.signed(8))))) else {
            throw Failure.unexpectedResponse
        }
        let root = try address(actor, path: [])
        let calculation = try #require(source.catalog.methods(at: []).first {
            $0.definition.sourceName == "projectedPreparationMinutes"
        })
        guard case .failure(.unauthorized) = actor.respond(to: .execute(.method(.init(
            receiver: root, method: calculation.definition.identifier,
            arguments: [.signed(3), .bool(false)], intent: .calculate)))) else {
            throw Failure.unexpectedResponse
        }
        #expect(actor.pendingReview == nil)
        #expect(document.content.servings == 4)
        #expect(document.revision == 1)
        #expect(document.commitCount == 0)
    }

    @Test func calculationOnlyInstructionsDoNotAdvertiseMutationOrCommands() {
        let instructions = SBJAIInstructions(context: .init(capabilities: [.staticDiscovery, .calculations], domainInstructions: "", verbosity: .standard, encodingGuidance: nil, strategyGuidance: nil, examples: nil, dataDefinition: nil)).text
        #expect(instructions.contains("authorized deterministic calculations"))
        #expect(instructions.contains("Application mutations are not available"))
        #expect(instructions.contains("External commands are not available"))
    }

    @Test func boundedValueReadRejectsOversizedPayloadRatherThanReturningPartialValue() throws {
        let document = self.document
        let actor = SBJRuntimeSchemaActor(source: source, host: SBJAIHost(read: { document.read() }), evidenceByteLimit: 1)
        let path: SBJDeclarationPath = [.property("ingredients"), .member, .property("name")]
        let target = selection(path, members: [.init(stepIndex: 1, selector: .ordinal(0))])
        let response = actor.respond(to: .read(.init(selection: target, projection: .value, page: all)))
        guard case .failure(.resourceLimit) = response else {
            Issue.record("Oversized value must return a resource limit"); return
        }
        let count = try read(actor, selection([.property("ingredients")]), projection: .count)
        #expect(count.elements.count == 1)
    }

    @Test func canonicalLeafAndComputedReadsReflectCurrentRevision() throws {
        let actor = makeActor()
        document.content.servings = 6
        let servings = try #require(read(actor, selection([.property("servings")])).elements.only)
        #expect(try value(servings) == .signed(6))
        #expect(!servings.isWritable)
        let calories = try #require(read(actor, selection([.property("totalCalories")])).elements.only)
        #expect(try value(calories) == .signed(Int64(document.content.totalCalories)))
        #expect(!calories.isWritable)
        document.allowsEditing = true
        document.revision += 1
        let writable = try #require(read(actor, selection([.property("servings")])).elements.only)
        #expect(writable.isWritable)
        #expect(writable.address.observedAt.revision == document.revision)
        #expect(document.commitCount == 0)
    }

    @Test func memberRequirementsAndEnumerationPreserveExactIdentities() throws {
        let actor = makeActor()
        let ingredients: SBJDeclarationPath = [.property("ingredients")]
        let name = ingredients + [.member, .property("name")]
        let request = SBJSchemaRequest.read(.init(selection: selection(name), projection: .value, page: all))
        guard case .failure(.memberRequired(let requirement)) = actor.respond(to: request) else { throw Failure.unexpectedResponse }
        #expect(requirement.stepIndex == 1)
        #expect(requirement.available.members.elements.count == document.content.ingredients.count)
        let parent = try address(actor, path: ingredients)
        guard case .selection(.members(let first)) = actor.respond(to: .selection(.enumerate(parent, page: .init(offset: 0, limit: 1)))),
              case .next(let next) = first.members.continuation else { throw Failure.unexpectedResponse }
        #expect(next == 1)
        let member = try #require(first.members.elements.only)
        #expect(member.title == document.content.ingredients.first?.name)
        #expect(member.ordinal == 0)
        let byIdentity = try #require(read(actor, selection(name, members: [.init(stepIndex: 1, selector: .identity(member.identity))])).elements.only)
        #expect(try value(byIdentity) == .text(document.content.ingredients[0].name))
        let second = try #require(read(actor, selection(name, members: [.init(stepIndex: 1, selector: .ordinal(1))])).elements.only)
        #expect(try value(second) == .text(document.content.ingredients[1].name))
        guard case .failure(.invalidPagination) = actor.respond(to: .selection(.enumerate(parent, page: .init(offset: -1, limit: 1)))) else { throw Failure.unexpectedResponse }
    }

    @Test func duplicateTitlesNeverBecomeAnArbitrarySelection() throws {
        let actor = makeActor()
        let path: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryValue, .property("quantity")]
        let ambiguous = SBJSchemaRequest.read(.init(selection: selection(path, members: [.init(stepIndex: 1, selector: .title("Olive oil"))]), projection: .value, page: all))
        guard case .failure(.ambiguousSelection(let candidates)) = actor.respond(to: ambiguous) else { throw Failure.unexpectedResponse }
        #expect(candidates.elements.count == 2)
        #expect(Set(candidates.elements.map(\.address)).count == 2)
        let exact = try #require(read(actor, selection(path, members: [.init(stepIndex: 1, selector: .dictionaryKey(.text("stock-002")))])).elements.only)
        #expect(try value(exact) == .decimal(2))
        document.content.pantryByID = ["*": .init(name: "Star", quantity: 7), "0": .init(name: "Zero", quantity: 9), "a/b~c": .init(name: "Slash", quantity: 3)]
        document.revision += 1
        let star = try #require(read(actor, selection(path, members: [.init(stepIndex: 1, selector: .dictionaryKey(.text("*")))])).elements.only)
        #expect(try value(star) == .decimal(7))
        let keyPath: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryKey]
        let slash = try #require(read(actor, selection(keyPath, members: [.init(stepIndex: 1, selector: .dictionaryKey(.text("a/b~c")))])).elements.only)
        #expect(try value(slash) == .text("a/b~c"))
        #expect(!slash.isWritable)
        let allValues = try read(actor, selection(path, members: [.init(stepIndex: 1, selector: .all)]))
        #expect(allValues.elements.count == 3)
    }

    @Test func literalPredicatesAndNestedWildcardsRemainStructural() throws {
        let actor = makeActor()
        let ingredient: SBJDeclarationPath = [.property("ingredients"), .member]
        let name = ingredient + [.property("name")]
        let first = document.content.ingredients[0]
        let match = try #require(read(actor, selection(name, members: [.init(stepIndex: 1, selector: .fieldEquals([.property("quantity")], .decimal(first.quantity)))])).elements.only)
        #expect(try value(match) == .text(first.name))
        let contains = try #require(read(actor, selection(name, members: [.init(stepIndex: 1, selector: .fieldContains([.property("name")], literal: "Cauliflower"))])).elements.only)
        #expect(try value(contains) == .text("Cauliflower"))
        let nested: SBJDeclarationPath = [.property("ingredientBatches"), .member, .member, .property("name")]
        let result = try read(actor, selection(nested, members: [.init(stepIndex: 1, selector: .all), .init(stepIndex: 2, selector: .all)]))
        #expect(try result.elements.map(value) == document.content.ingredientBatches.flatMap { $0.map { SBJSchemaValue.text($0.name) } })
        let selected = try read(actor, selection(ingredient, members: [.init(stepIndex: 1, selector: .all)]),
                                projection: .properties([[.property("name")], [.property("quantity")]]), page: .init(offset: 1, limit: 2))
        #expect(selected.total == document.content.ingredients.count * 2)
        #expect(try selected.elements.map(value) == [.decimal(first.quantity), .text(document.content.ingredients[1].name)])
    }

    @Test func missingOptionalInactiveCaseEmptyAndAtomicAreDistinct() throws {
        let actor = makeActor()
        let optional: SBJDeclarationPath = [.property("optionalGarnish")]
        let absent = try #require(read(actor, selection(optional)).elements.only)
        #expect(try value(absent) == .null)
        guard case .unset? = absent.state else { throw Failure.unexpectedResponse }
        let presence = try #require(read(actor, selection(optional), projection: .presence).elements.only)
        guard case .presence(false) = presence.content else { throw Failure.unexpectedResponse }
        let missing = SBJSchemaRequest.read(.init(selection: selection(optional + [.optionalMember, .property("name")]), projection: .value, page: all))
        guard case .failure(.runtimeState(_, .unset)) = actor.respond(to: missing) else { throw Failure.unexpectedResponse }
        let inactive: SBJDeclarationPath = [.property("temperatureAdjustment"), .enumPayload(caseName: "oven", name: "Explanation")]
        guard case .failure(.runtimeState(_, .inactive)) = actor.respond(to: .read(.init(selection: selection(inactive), projection: .value, page: all))) else { throw Failure.unexpectedResponse }
        let empty = try #require(read(actor, selection([.property("optionalIngredientBatch"), .optionalMember]), projection: .count).elements.only)
        guard case .count(0) = empty.content, case .empty? = empty.state else { throw Failure.unexpectedResponse }
        let optionalCount = try #require(read(actor, selection([.property("optionalIngredientBatch")]), projection: .count).elements.only)
        guard case .count(1) = optionalCount.content else { throw Failure.unexpectedResponse }
        let measure = try #require(read(actor, selection([.property("panDepth"), .optionalMember])).elements.only)
        guard case .measurement(let amount, _) = try value(measure) else { throw Failure.unexpectedResponse }
        #expect(amount == 2)
        let child = try #require(read(actor, selection([.property("panDepth"), .optionalMember]), projection: .children).elements.only)
        guard case .children(let page) = child.content else { throw Failure.unexpectedResponse }
        #expect(page.elements.isEmpty)
    }

    @Test func issuedReferencesAreRevisionBoundAndCannotBeForged() throws {
        let actor = makeActor()
        let path: SBJDeclarationPath = [.property("ingredients"), .member, .property("name")]
        let selected = selection(path, members: [.init(stepIndex: 1, selector: .ordinal(0))])
        let reference = try #require(references(actor, selected).only)
        guard case .selection(.revalidated(let current)) = actor.respond(to: .selection(.revalidate(reference))) else { throw Failure.unexpectedResponse }
        #expect(current.referenceID == reference.referenceID)
        let forged = SBJResolvedReference(address: reference.address, referenceID: "unissued")
        guard case .failure(.staleReference) = actor.respond(to: .selection(.revalidate(forged))) else { throw Failure.unexpectedResponse }
        let fresh = try #require(read(actor, .references([reference])).elements.only)
        #expect(try value(fresh) == .text(document.content.ingredients[0].name))
        document.content.ingredients.reverse()
        document.revision += 1
        guard case .failure(.staleReference) = actor.respond(to: .selection(.revalidate(reference))) else { throw Failure.unexpectedResponse }
        guard case .failure(.staleRevision) = actor.respond(to: .read(.init(selection: .instances([reference.address]), projection: .value, page: all))) else { throw Failure.unexpectedResponse }
        let replacement = try #require(references(actor, selected).only)
        #expect(replacement.referenceID != reference.referenceID)
    }

    @Test func referenceHistoryNeverRebindsExpiredOrForgedIDs() throws {
        let actor = makeActor()
        let target = try #require(references(actor, selection([.property("servings")])).only)
        let forged = SBJResolvedReference(address: target.address, referenceID: "forged")
        guard case .selection(.history(let page, let expired)) = actor.respond(to: .selection(.history([target, forged], page: all))) else { throw Failure.unexpectedResponse }
        #expect(page.elements.map(\.referenceID) == [target.referenceID])
        #expect(expired == 1)
        document.revision += 1
        guard case .selection(.history(let stale, let staleCount)) = actor.respond(to: .selection(.history([target], page: all))) else { throw Failure.unexpectedResponse }
        #expect(stale.elements.isEmpty)
        #expect(staleCount == 1)
    }

    @Test func calculationsUseExactOverloadsTypedArgumentsAndHostAuthorization() throws {
        let actor = makeActor()
        let root = try address(actor, path: [])
        let method = try #require(source.catalog.methods(at: []).first { $0.definition.sourceName == "projectedPreparationMinutes" })
        func invoke(_ arguments: [SBJSchemaValue]) -> SBJSchemaResponse {
            actor.respond(to: .execute(.method(.init(receiver: root, method: method.definition.identifier, arguments: arguments, intent: .calculate))))
        }
        guard case .execution(.calculation(let calculation)) = invoke([.signed(3), .bool(false)]) else { throw Failure.unexpectedResponse }
        #expect(calculation.value == .signed(60))
        guard case .execution(.calculation(let none)) = invoke([.signed(0), .bool(true)]) else { throw Failure.unexpectedResponse }
        #expect(none.value == .null)
        guard case .failure(.invalidArgument(let index, _, _)) = invoke([.text("3"), .bool(false)]) else { throw Failure.unexpectedResponse }
        #expect(index == 0)
        guard case .failure(.invalidArgument) = invoke([.signed(3)]) else { throw Failure.unexpectedResponse }
        document.permitsCalculations = false
        guard case .failure(.unauthorized) = invoke([.signed(3), .bool(false)]) else { throw Failure.unexpectedResponse }
        document.permitsCalculations = true
        let mutation = try #require(source.catalog.methods(at: []).first { $0.definition.sourceName == "scaleRecipe" })
        guard case .failure(.unsupportedOperation) = actor.respond(to: .execute(.method(.init(receiver: root, method: mutation.definition.identifier, arguments: [.signed(8)], intent: .calculate)))) else { throw Failure.unexpectedResponse }
        #expect(document.content.servings == 4)
        #expect(document.commitCount == 0)
    }

    @Test func nestedCalculationUsesTheResolvedDictionaryMemberNotItsTitle() throws {
        let actor = makeActor()
        let owner: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryValue]
        let receiver = try address(actor, path: owner, members: [.init(stepIndex: 1, selector: .dictionaryKey(.text("stock-002")))])
        let method = try #require(source.catalog.methods(at: owner).first { $0.definition.sourceName == "scaledQuantity" })
        guard case .execution(.calculation(let result)) = actor.respond(to: .execute(.method(.init(receiver: receiver, method: method.definition.identifier, arguments: [.decimal(3)], intent: .calculate)))) else { throw Failure.unexpectedResponse }
        #expect(result.value == .decimal(6))
        #expect(document.content.pantryByID["stock-002"]?.quantity == 2)
        #expect(document.content.pantryByID["stock-001"]?.quantity == 1)
        #expect(document.commitCount == 0)
    }
}

private extension Array {
    var only: Element? { count == 1 ? first : nil }
}
#endif
