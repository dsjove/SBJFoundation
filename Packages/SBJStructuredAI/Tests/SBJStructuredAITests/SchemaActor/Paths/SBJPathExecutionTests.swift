#if DEBUG
import SBJStructuredSemantics
import Foundation
import SBJStructure
import Testing
@testable import SBJStructuredAI

@MainActor
@Suite("Ordered-path runtime execution")
struct SBJPathExecutionTests {
	private enum TestFailure: Error { case commitUncertain, revisionMismatch, unexpectedResponse }

	@MainActor private final class Document {
		var content = SBJStructureSampleModel()
		var revision = 1
		var reads = 0
		var commits = 0
		var available = true
		var allowsEditing = true
		var policy: SBJStructuralMutationAuthorization = .review
		var policyAfterProposal: SBJStructuralMutationAuthorization?
		var failAfterCommit = false

		func read() -> SBJStructuralDocument<SBJStructureSampleModel>? {
			reads += 1
			guard available else { return nil }
			return .init(id: "recipe", revision: revision, content: content, isolation: .valueSemantic, allowsEditing: allowsEditing)
		}

		func commit(_ candidate: SBJStructureSampleModel, expected: SBJStructuralDocument<SBJStructureSampleModel>) throws {
			guard expected.revision == revision else { throw TestFailure.revisionMismatch }
			content = candidate
			revision += 1
			commits += 1
			if failAfterCommit { throw TestFailure.commitUncertain }
		}
	}

	private let document = Document()
	private let source = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)

	private func makeActor(editable: Bool, evidenceBytes: Int) -> SBJRuntimeSchemaActor<SBJStructureSampleModel> {
		let document = self.document
		let commit: SBJAIHost<SBJStructureSampleModel>.Commit?
		if editable { commit = { candidate, expected in try document.commit(candidate, expected: expected) } }
		else { commit = nil }
		let host = SBJAIHost(read: { document.read() }, commit: commit, mutationAuthorization: { review in
			let policy = document.policy
			if review != nil, let next = document.policyAfterProposal { document.policy = next; document.policyAfterProposal = nil }
			return policy
		})
		return .init(source: source, host: host, evidenceByteLimit: evidenceBytes)
	}

	private func title(_ path: SBJDeclarationPath) throws -> String {
		try #require(source.catalog.declarations.first { $0.path == path }).primaryName
	}

	private func read(_ path: SBJResolvedKeyPath, actor: SBJRuntimeSchemaActor<SBJStructureSampleModel>) async throws -> SBJSchemaValue {
		guard case .read(let result) = await actor.respond(toPath: .read(path: path)), case .value(let value) = result.content else { throw TestFailure.unexpectedResponse }
		#expect(result.path == path)
		return value
	}

	private func failure(_ path: SBJResolvedKeyPath, _ reason: SBJPathFailure.Reason) -> SBJPathResponse {
		.failure(.init(path: path, reason: reason))
	}

	@Test func rootReadReturnsOnlyImmediateNames() async throws {
		let actor = makeActor(editable: false, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [])
		guard case .read(let result) = await actor.respond(toPath: .read(path: path)),
			  case .describe(let description) = await actor.respond(toPath: .describe(path: path)) else { throw TestFailure.unexpectedResponse }
		#expect(result.content == .scoped)
		#expect(result.members == description.children)
		#expect(result.membersComplete == true)
		#expect(!result.ordered)
		#expect(SBJPathResponse.read(result).encodingNode == .object([
			"path": .array([]),
			"members": .array(description.children.map(SBJEncodingNode.string)),
			"complete": .boolean(true)
		]))
	}

	@Test func compoundOwnershipAndWriteCommitAsOneReviewedCandidate() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let collection = SBJResolvedKeyPath(keys: [try title([.property("ingredients")])])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let target = SBJResolvedKeyPath(components: collection.components + [.ordinal(1), .key(quantity)])
		let ids = document.content.ingredients.map(\.id)
		let amount = document.content.ingredients[2].quantity + 1
		let operations: [SBJSemanticTransformation] = [
			.move(collection: collection, member: .ordinal(3), destination: .first),
			.write(path: target, value: .decimal(amount)),
			.insert(collection: collection, destination: .last, value: .object(["name": .text("Additional ingredient")])),
			.removeMember(collection: collection, member: .ordinal(2))
		]
		#expect(await actor.respond(toPath: .transform(operations)) == .transform(.init(outcome: .awaitingReview)))
		let review = try #require(actor.pendingReview)
		#expect(document.commits == 0 && document.content.ingredients.map(\.id) == ids)
		#expect(await actor.resolvePathReview(review.id, decision: .approve) == .transform(.init(outcome: .committed)))
		#expect(document.commits == 1)
		#expect(document.content.ingredients.first?.id == ids[2])
		#expect(document.content.ingredients.first?.quantity == amount)
		#expect(document.content.ingredients.last?.name == "Additional ingredient")
		#expect(!document.content.ingredients.map(\.id).contains(ids[0]))
		#expect(actor.pendingReview == nil)
		#expect(await actor.resolvePathReview(review.id, decision: .approve) == .failure(.init(path: nil, reason: .unauthorized)))
	}

	@Test func invalidBatchReturnsFailingAddressAndDoesNotCommit() async throws {
		document.policy = .automatic
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let collection = SBJResolvedKeyPath(keys: [try title([.property("ingredients")])])
		let missing = SBJResolvedKeyPath(components: collection.components + [.ordinal(999)])
		let ids = document.content.ingredients.map(\.id)
		#expect(await actor.respond(toPath: .transform([
			.move(collection: collection, member: .ordinal(2), destination: .first),
			.write(path: missing, value: .signed(1))
		])) == failure(missing, .invalidPath))
		#expect(document.commits == 0 && actor.pendingReview == nil)
		#expect(document.content.ingredients.map(\.id) == ids)
	}

	@Test func ordinalEvidenceCanBeRefreshedAfterRevisionChange() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let collection = SBJResolvedKeyPath(keys: [try title([.property("ingredients")])])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let member = SBJResolvedKeyPath(components: collection.components + [.ordinal(1)])
		let target = SBJResolvedKeyPath(components: member.components + [.key(quantity)])
		_ = try await read(target, actor: actor)
		document.revision += 1
		#expect(await actor.respond(toPath: .read(path: target)) == failure(target, .stalePath))
		_ = await actor.respond(toPath: .resolve(keys: collection.keys))
		guard case .read(let collectionRead) = await actor.respond(toPath: .read(path: collection)) else { throw TestFailure.unexpectedResponse }
		#expect(collectionRead.content == .scoped)
		#expect(collectionRead.members == document.content.ingredients.map(\.name))
		#expect(collectionRead.membersComplete == true && collectionRead.ordered)
		guard case .object(let encoded) = SBJPathResponse.read(collectionRead).encodingNode else { throw TestFailure.unexpectedResponse }
		#expect(encoded["members"] == .array(document.content.ingredients.map { .string($0.name) }))
		#expect(encoded["ordered"] == .boolean(true))
		#expect(encoded["complete"] == .boolean(true))
		guard case .describe = await actor.respond(toPath: .describe(path: member)) else { throw TestFailure.unexpectedResponse }
		#expect(try await read(target, actor: actor) == .decimal(document.content.ingredients[0].quantity))
	}

	@Test func liveResolveAndReadUseOneSnapshotAndOnlyExactCanonicalKeys() async throws {
		let actor = makeActor(editable: false, evidenceBytes: 256 * 1024)
		let servings = try title([.property("servings")])
		let path = SBJResolvedKeyPath(keys: [servings])
		guard case .resolve(let resolution) = await actor.respond(toPath: .resolve(keys: [servings.lowercased()])) else { throw TestFailure.unexpectedResponse }
		#expect(document.reads == 1)
		let index = try #require(resolution.candidates.firstIndex { $0.containsResolvedPath(path) })
		let declaration = try #require(resolution.declarations[index])
		#expect(declaration.optionalDepth == 0)
		#expect(declaration.hasValue)
		#expect(!declaration.hasChildren)
		#expect(declaration.valueType == String(describing: Int.self))
		#expect(declaration.valueWritable)
		let metadata = try #require(source.catalog.declarations.first { $0.sourceName == "servings" })
		#expect(declaration.valueSummary == metadata.nomenclature?.summary)
		#expect(resolution.candidates.contains { $0.containsResolvedPath(path) })
		#expect(try await read(path, actor: actor) == .signed(Int64(document.content.servings)))
		#expect(document.reads == 2)
		let wrongCase = SBJResolvedKeyPath(keys: [servings.lowercased()])
		#expect(wrongCase != path)
		#expect(await actor.respond(toPath: .read(path: wrongCase)) == failure(wrongCase, .invalidPath))
		let ingredients = try title([.property("ingredients")])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let item = document.content.ingredients[0]
		let concrete = SBJResolvedKeyPath(keys: [ingredients, item.name, quantity])
		#expect(try await read(concrete, actor: actor) == .decimal(item.quantity))
		let partial = SBJResolvedKeyPath(keys: [ingredients, quantity])
		#expect(await actor.respond(toPath: .read(path: partial)) == failure(partial, .invalidPath))
		let note = SBJResolvedKeyPath(keys: [try title([.property("optionalChefNote")])])
		#expect(try await read(note, actor: actor) == .null)
		let batch = SBJResolvedKeyPath(keys: [try title([.property("optionalIngredientBatch")])])
		guard case .read(let batchRead) = await actor.respond(toPath: .read(path: batch)) else { throw TestFailure.unexpectedResponse }
		#expect(batchRead.content == .scoped)
		#expect(batchRead.members == [])
		#expect(batchRead.membersComplete == true)
		document.content.optionalIngredientBatch = nil
		document.revision += 1
		_ = await actor.respond(toPath: .resolve(keys: batch.keys))
		guard case .read(let absentBatch) = await actor.respond(toPath: .read(path: batch)) else { throw TestFailure.unexpectedResponse }
		#expect(absentBatch.content == .state(.unset))
		#expect(absentBatch.members == [])
		#expect(absentBatch.membersComplete == true)
		let readsBeforeDenied = document.reads
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(6))) == failure(path, .unauthorized))
		#expect(document.reads == readsBeforeDenied && document.commits == 0)
		#expect(actor.pendingReview == nil)
	}

	@Test func collectionOwnerDoesNotClaimALogicalValue() throws {
		let name = try title([.property("ingredients")])
		let path = SBJResolvedKeyPath(keys: [name])
		let response = source.respond(toPath: .resolve(keys: [name]))
		guard case .resolve(let resolution) = response else { throw TestFailure.unexpectedResponse }
		let index = try #require(resolution.candidates.firstIndex { $0.containsResolvedPath(path) })
		let facts = try #require(resolution.declarations[index])
		#expect(!facts.hasValue)
		#expect(facts.hasChildren)
		#expect(!facts.valueWritable)
		#expect(facts.valueType == nil)
		#expect(facts.valueSummary == nil)
		guard case .object(let fields) = response.encodingNode,
			  case .array(let candidates)? = fields["candidates"],
			  case .object(let candidate) = candidates[index] else { throw TestFailure.unexpectedResponse }
		#expect(candidate["hasValue"] == .boolean(false))
		#expect(candidate["hasChildren"] == nil)
		#expect(candidate["valueWritable"] == .boolean(false))
		#expect(candidate["valueType"] == nil)
	}

	@Test func boundedReadAndOperandRejectWithoutReturningPartialValues() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 8)
		let summary = SBJResolvedKeyPath(keys: [try title([.property("summary")])])
		#expect(await actor.respond(toPath: .read(path: summary)) == failure(summary, .resourceLimit))
		#expect(await actor.respond(toPath: .write(path: summary, value: .text("more than eight bytes"))) == failure(summary, .resourceLimit))
		#expect(actor.pendingReview == nil && document.commits == 0)
	}

	@Test func explicitNullClearsOptionalThroughStructuralReview() async throws {
		document.content.optionalChefNote = "Keep warm"
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [try title([.property("optionalChefNote")])])
		#expect(await actor.respond(toPath: .write(path: path, value: .null)) == .write(.init(path: path, outcome: .awaitingReview)))
		let review = try #require(actor.pendingReview)
		#expect(document.content.optionalChefNote == "Keep warm" && document.commits == 0)
		guard case .write(let result) = await actor.resolvePathReview(review.id, decision: .approve),
			  case .committed = result.outcome else { Issue.record("Expected committed optional clear"); return }
		#expect(document.content.optionalChefNote == nil && document.commits == 1)
	}

	@Test func exactWriteStagesHostReviewAndApprovalCommitsAtMostOnce() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [try title([.property("servings")])])
		let initial = document.content.servings
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(6))) == .write(.init(path: path, outcome: .awaitingReview)))
		let first = try #require(actor.pendingReview)
		guard case .document(let changes) = first.content else { throw TestFailure.unexpectedResponse }
		let servingsTitle = try title([.property("servings")])
		let change = try #require(changes.first { $0.address == servingsTitle })
		#expect(change.before == .signed(Int64(initial)))
		#expect(change.after == .signed(6))
		#expect(change.before?.reviewText == String(initial))
		#expect(change.after?.reviewText == "6")
		#expect(document.content.servings == initial && document.commits == 0)
		#expect(await actor.resolvePathReview(first.id, decision: .reject) == .write(.init(path: path, outcome: .rejected)))
		#expect(actor.pendingReview == nil && document.commits == 0)
		#expect(await actor.respond(toPath: .write(path: path, value: .text("6"))) == .write(.init(path: path, outcome: .awaitingReview)))
		let review = try #require(actor.pendingReview)
		let committed = await actor.resolvePathReview(review.id, decision: .approve)
		guard case .write(let result) = committed, case .committed(let value) = result.outcome else { throw TestFailure.unexpectedResponse }
		#expect(result.path == path)
		#expect(value == .signed(6))
		#expect(document.content.servings == 6 && document.commits == 1)
		#expect(actor.pendingReview == nil)
		#expect(await actor.resolvePathReview(review.id, decision: .approve) == .failure(.init(path: nil, reason: .unauthorized)))
		#expect(document.commits == 1)
	}

	@Test func automaticAssignmentToSelectedCollectionMemberDoesNotChangeSiblings() async throws {
		document.policy = .automatic
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let ingredients = try title([.property("ingredients")])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let old = document.content.ingredients.map(\.quantity)
		let path = SBJResolvedKeyPath(keys: [ingredients, document.content.ingredients[0].name, quantity])
		guard case .write(let result) = await actor.respond(toPath: .write(path: path, value: .decimal(3))), case .committed = result.outcome else { throw TestFailure.unexpectedResponse }
		#expect(document.content.ingredients[0].quantity == 3)
		#expect(Array(document.content.ingredients.dropFirst().map(\.quantity)) == Array(old.dropFirst()))
		#expect(document.commits == 1 && actor.pendingReview == nil)
	}

	@Test func incompatibleValuesInvalidInvariantsAndAmbiguousNamesCannotStage() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [try title([.property("servings")])])
		guard case .failure(let invalid) = await actor.respond(toPath: .write(path: path, value: .text("six"))), case .invalidValue = invalid.reason else { throw TestFailure.unexpectedResponse }
		guard case .failure(let outsideRange) = await actor.respond(toPath: .write(path: path, value: .signed(0))), case .validationFailed = outsideRange.reason else { throw TestFailure.unexpectedResponse }
		#expect(document.content.servings == 4 && document.commits == 0 && actor.pendingReview == nil)
		document.content.ingredients[1].name = document.content.ingredients[0].name
		document.revision += 1
		let ingredients = try title([.property("ingredients")])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let name = document.content.ingredients[0].name
		let freshActor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let ambiguous = SBJResolvedKeyPath(keys: [ingredients, name, quantity])
		#expect(await freshActor.respond(toPath: .write(path: ambiguous, value: .decimal(7))) == failure(ambiguous, .ambiguousPath))
		#expect(document.commits == 0 && freshActor.pendingReview == nil)
	}

	@Test func reusedMemberNameRequiresFreshEvidenceAfterRevisionChange() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let ingredients = try title([.property("ingredients")])
		let quantity = try title([.property("ingredients"), .member, .property("quantity")])
		let servings = try title([.property("servings")])
		let name = document.content.ingredients[0].name
		let path = SBJResolvedKeyPath(keys: [ingredients, name, quantity])
		guard case .resolve(let previous) = await actor.respond(toPath: .resolve(keys: [ingredients, quantity])) else { throw TestFailure.unexpectedResponse }
		#expect(previous.candidates.contains { $0.containsResolvedPath(path) })
		let oldQuantity = document.content.ingredients[0].quantity
		#expect(try await read(path, actor: actor) == .decimal(oldQuantity))
		document.content.ingredients[0] = .init(name: name, quantity: 9)
		document.revision += 1
		#expect(await actor.respond(toPath: .read(path: path)) == failure(path, .stalePath))
		#expect(await actor.respond(toPath: .write(path: path, value: .decimal(4))) == failure(path, .stalePath))
		_ = await actor.respond(toPath: .resolve(keys: [servings]))
		#expect(await actor.respond(toPath: .read(path: path)) == failure(path, .stalePath))
		_ = await actor.respond(toPath: .resolve(keys: [ingredients, name, quantity]))
		#expect(try await read(path, actor: actor) == .decimal(9))
		#expect(document.commits == 0)
	}

	@Test func staleReviewAndAuthorizationChangesFailWithoutCommit() async throws {
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [try title([.property("servings")])])
		_ = await actor.respond(toPath: .write(path: path, value: .signed(6)))
		let review = try #require(actor.pendingReview)
		document.revision += 1
		#expect(await actor.resolvePathReview(review.id, decision: .approve) == .write(.init(path: path, outcome: .invalidated)))
		#expect(document.commits == 0 && actor.pendingReview == nil)
		_ = await actor.respond(toPath: .resolve(keys: path.keys))
		_ = await actor.respond(toPath: .write(path: path, value: .signed(6)))
		let denied = try #require(actor.pendingReview)
		document.policy = .prohibited
		#expect(await actor.resolvePathReview(denied.id, decision: .approve) == failure(path, .unauthorized))
		#expect(document.commits == 0 && actor.pendingReview == nil)
		document.policy = .automatic
		document.policyAfterProposal = .review
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(6))) == failure(path, .unauthorized))
		#expect(document.commits == 0 && actor.pendingReview == nil)
	}

	@Test func uncertainCommitIsNotRetriedAndRequiresExplicitSynchronization() async throws {
		document.policy = .automatic
		document.failAfterCommit = true
		let actor = makeActor(editable: true, evidenceBytes: 256 * 1024)
		let path = SBJResolvedKeyPath(keys: [try title([.property("servings")])])
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(6))) == .write(.init(path: path, outcome: .indeterminate)))
		#expect(document.commits == 1 && actor.pendingReview == nil)
		_ = await actor.respond(toPath: .resolve(keys: path.keys))
		#expect(try await read(path, actor: actor) == .signed(6))
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(7))) == failure(path, .unauthorized))
		#expect(document.commits == 1)
		// Host synchronization, not a model-issued review or retry.
		document.failAfterCommit = false
		actor.invalidateRuntime()
		#expect(await actor.respond(toPath: .write(path: path, value: .signed(7))) == failure(path, .stalePath))
		_ = await actor.respond(toPath: .resolve(keys: path.keys))
		guard case .write(let result) = await actor.respond(toPath: .write(path: path, value: .signed(7))), case .committed = result.outcome else { throw TestFailure.unexpectedResponse }
		#expect(document.commits == 2 && document.content.servings == 7)
	}
}
#endif
