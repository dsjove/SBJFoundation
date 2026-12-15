#if DEBUG
import SBJStructuredSemantics
import SBJStructure
import Testing
@testable import SBJStructuredAI

@Suite("Static Information Source")
struct SBJStaticSchemaActorTests {
    private let actor = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
    private let edgeActor = SBJSchemaActor(type: SBJStructureSampleEdgeModel.self, options: .all, maximumDepth: 64)
    private let all = SBJSchemaPageRequest(offset: 0, limit: Int.max)

    private func declarations(_ response: SBJSchemaResponse) throws -> SBJSchemaPage<SBJDeclarationRecord> {
        guard case .discovery(.declarations(let result)) = response else { throw TestFailure.unexpectedResponse }
        return result
    }

    private func inspect(_ address: SBJDeclarationAddress, facets: Set<SBJDeclarationFacet>, source: SBJSchemaActor? = nil) throws -> SBJDeclarationRecord {
        guard case .discovery(.inspection(let result)) = (source ?? actor).respond(to: .discovery(.inspect(.init(address: address, facets: facets)))) else {
            throw TestFailure.unexpectedResponse
        }
        return result
    }

    private enum TestFailure: Error { case unexpectedResponse }

    @Test func rootsAndExactIDsHaveStableIdentity() throws {
        let roots = try declarations(actor.respond(to: .discovery(.roots(all))))
        let servings = try #require(roots.elements.first { $0.declaration.path == [.property("servings")] })
        let byID = try inspect(.identifier(servings.id), facets: [.structure, .constraints, .nomenclature])
        let byPath = try inspect(.path([.property("servings")]), facets: [.structure, .constraints])
        #expect(byID.id == byPath.id)
        #expect(ObjectIdentifier(byID.declaration.declaredType) == ObjectIdentifier(Int.self))
        #expect(byID.declaration.nomenclature == SBJStructureSampleModel.servingsNomenclature)
        #expect(SBJConstraintProjection(byID.declaration.constraints).integerRange == 1...24)
        let garnish = try inspect(.path([.property("garnish")]), facets: [.nomenclature])
        #expect(garnish.declaration.aliases == SBJStructureSampleModel.garnishNomenclature.aliases)
        let anotherActor = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 64)
        guard case .failure(.unknownDeclaration(.identifier(let rejected))) = anotherActor.respond(to: .discovery(.inspect(.init(address: .identifier(servings.id), facets: [.structure])))) else {
            Issue.record("A foreign catalog ID was accepted"); return
        }
        #expect(rejected == servings.id)
        let alias = try #require(SBJStructureSampleModel.garnishNomenclature.aliases.last)
        let incorrect = SBJDeclarationAddress.path([.property(alias)])
        guard case .failure(.unknownDeclaration(let rejectedPath)) = actor.respond(to: .discovery(.inspect(.init(address: incorrect, facets: [.structure])))) else {
            Issue.record("Nomenclature was silently substituted for an address"); return
        }
        #expect(rejectedPath == incorrect)
    }

    @Test func dictionaryChildrenKeepCanonicalPathsAndConstraints() throws {
        let path: SBJDeclarationPath = [.property("pantryByID")]
        let parent = try inspect(.path(path), facets: [.structure, .relationships])
        let children = try declarations(actor.respond(to: .discovery(.children(.identifier(parent.id), page: all))))
        let key = try #require(children.elements.first { $0.declaration.path == path + [.member, .dictionaryKey] })
        let value = try #require(children.elements.first { $0.declaration.path == path + [.member, .dictionaryValue] })
        #expect(children.elements.count == 2)
        #expect(Set(parent.relationships.map(\.target)) == Set([.identifier(key.id), .identifier(value.id)]))
        #expect(!key.declaration.isWritable)
        #expect(value.declaration.isWritable)
        let slot = SBJDeclarationAddress.path(path + [.member])
        guard case .failure(.unknownDeclaration(let rejected)) = actor.respond(to: .discovery(.inspect(.init(address: slot, facets: [.structure])))) else {
            Issue.record("Virtual dictionary slot became a declaration"); return
        }
        #expect(rejected == slot)
        // The recipe dictionary does not declare key/value constraints.
        let constrained: SBJDeclarationPath = [.property("lookup"), .member]
        let constrainedKey = try inspect(.path(constrained + [.dictionaryKey]), facets: [.constraints], source: edgeActor)
        let constrainedValue = try inspect(.path(constrained + [.dictionaryValue]), facets: [.constraints], source: edgeActor)
        #expect(!constrainedKey.declaration.constraints.isEmpty)
        #expect(!constrainedValue.declaration.constraints.isEmpty)
    }

    @Test func emptyOptionalEnumAndAtomicTypesRemainDiscoverable() throws {
        let optional = try inspect(.path([.property("optionalGarnish"), .optionalMember, .property("name")]), facets: [.structure, .nomenclature])
        #expect(ObjectIdentifier(optional.declaration.declaredType) == ObjectIdentifier(String.self))
        let nestedPath: SBJDeclarationPath = [.property("ingredientBatches"), .member, .member, .property("name")]
        let setMember = try inspect(.path([.property("tags"), .member]), facets: [.structure])
        #expect(ObjectIdentifier(setMember.declaration.declaredType) == ObjectIdentifier(String.self))
        let nested = try inspect(.path(nestedPath), facets: [.structure])
        #expect(ObjectIdentifier(nested.declaration.declaredType) == ObjectIdentifier(String.self))
        let inactive = try inspect(.path([.property("temperatureAdjustment"), .enumPayload(caseName: "oven", name: "Explanation")]), facets: [.structure])
        #expect(ObjectIdentifier(inactive.declaration.declaredType) == ObjectIdentifier(String.self))
        // Same payload label in distinct cases and deeper heterogeneous containers.
        let structuredPayload = try inspect(.path([.property("choice"), .enumPayload(caseName: "absent", name: "Item"), .property("name")]), facets: [.structure], source: edgeActor)
        #expect(ObjectIdentifier(structuredPayload.declaration.declaredType) == ObjectIdentifier(String.self))
        let named = try inspect(.path([.property("choice"), .enumPayload(caseName: "named", name: "Label")]), facets: [.structure], source: edgeActor)
        let numeric = try inspect(.path([.property("choice"), .enumPayload(caseName: "numeric", name: "Label")]), facets: [.structure], source: edgeActor)
        #expect(named.id != numeric.id)
        #expect(ObjectIdentifier(named.declaration.declaredType) == ObjectIdentifier(String.self))
        #expect(ObjectIdentifier(numeric.declaration.declaredType) == ObjectIdentifier(Int.self))
        let deep: SBJDeclarationPath = [.property("nested"), .optionalMember, .member, .member, .dictionaryValue, .optionalMember, .member, .property("rank")]
        let deepValue = try inspect(.path(deep), facets: [.structure], source: edgeActor)
        #expect(ObjectIdentifier(deepValue.declaration.declaredType) == ObjectIdentifier(Int.self))
        let atomic = try inspect(.path([.property("panDepth"), .optionalMember]), facets: [.structure])
        #expect(atomic.declaration.isAtomic)
        let descendants = try declarations(actor.respond(to: .discovery(.descendants(.identifier(atomic.id), page: all))))
        #expect(descendants.elements.isEmpty)
        guard case .complete = descendants.continuation else { Issue.record("Atomic leaf was truncated"); return }
    }

    @Test func filtersAndMethodsRespectStaticDeclarations() throws {
        let recipeRoots = try declarations(actor.respond(to: .discovery(.roots(all))))
        #expect(recipeRoots.elements.contains { $0.declaration.path == [.property("totalCalories")] && !$0.declaration.isWritable })
        #expect(!recipeRoots.elements.contains { $0.declaration.path == [.property("importSource")] })
        let recipeOperations = try inspect(.path([]), facets: [.operations])
        #expect(recipeOperations.methods.contains { $0.definition.sourceName == "scaleRecipe" && $0.definition.effect == .documentMutation })
        #expect(recipeOperations.methods.contains { $0.definition.sourceName == "projectedPreparationMinutes" && $0.definition.effect == .calculation })
        // The shared supplemental model covers immutable storage, explicit exclusion and overloads.
        let roots = try declarations(edgeActor.respond(to: .discovery(.roots(all))))
        #expect(roots.elements.contains { $0.declaration.path == [.property("fixed")] && !$0.declaration.isWritable })
        #expect(roots.elements.contains { $0.declaration.path == [.property("computed")] && $0.declaration.storage == .computed })
        #expect(!roots.elements.contains { $0.declaration.path == [.property("hidden")] })
        let filtered = SBJSchemaActor(type: SBJStructureSampleEdgeModel.self, options: .editor.subtracting(.computed), maximumDepth: 64)
        let writable = try declarations(filtered.respond(to: .discovery(.roots(all))))
        #expect(!writable.elements.contains { $0.declaration.path == [.property("fixed")] || $0.declaration.path == [.property("computed")] })
        let included = SBJSchemaActor(type: SBJStructureSampleEdgeModel.self, options: .definition, maximumDepth: 64)
        let expanded = try declarations(included.respond(to: .discovery(.roots(all))))
        #expect(expanded.elements.contains { $0.declaration.path == [.property("hidden")] })
        #expect(!expanded.elements.contains { $0.declaration.path == [.property("excluded")] })
        let navigation = try inspect(.path([]), facets: [.structure], source: edgeActor)
        #expect(navigation.methods.isEmpty)
        #expect(navigation.relationships.isEmpty)
        let operations = try inspect(.path([]), facets: [.operations], source: edgeActor)
        let methods = operations.methods.filter { $0.definition.sourceName == "calculate" }
        #expect(methods.count == 2)
        #expect(Set(methods.map { $0.definition.identifier }).count == 2)
        #expect(methods.allSatisfy { $0.definition.effect == .calculation && $0.ownerPath.isEmpty })
        #expect(!roots.elements.contains { $0.declaration.path == [.property("calculate")] })
        let scalar = try inspect(.path([.property("fixed")]), facets: [.operations], source: edgeActor)
        #expect(scalar.valueOperations?.isEmpty == true)
        let writableScalar = try inspect(.path([.property("rank")]), facets: [.operations], source: edgeActor)
        #expect(writableScalar.valueOperations == nil) // Static metadata cannot assert live capabilities.
    }

    @Test func pagingIsStableAndInvalidOffsetsAreRejected() throws {
        let whole = try declarations(actor.respond(to: .discovery(.descendants(.path([]), page: all))))
        var ids: [SBJDeclarationID] = []
        var offset = 0
        while true {
            let page = try declarations(actor.respond(to: .discovery(.descendants(.path([]), page: .init(offset: offset, limit: 3)))))
            ids += page.elements.map(\.id)
            #expect(page.total == whole.elements.count)
            if case .next(let next) = page.continuation {
                try #require(next > offset)
                offset = next
            } else {
                guard case .complete = page.continuation else { throw TestFailure.unexpectedResponse }
                break
            }
        }
        #expect(ids == whole.elements.map(\.id))
        for page in [SBJSchemaPageRequest(offset: -1, limit: 1), .init(offset: 0, limit: 0), .init(offset: Int.max, limit: Int.max)] {
            guard case .failure(.invalidPagination) = actor.respond(to: .discovery(.roots(page))) else {
                Issue.record("Invalid page accepted"); continue
            }
        }
        let emptyEnd = try declarations(actor.respond(to: .discovery(.descendants(.path([]), page: .init(offset: ids.count, limit: Int.max)))))
        #expect(emptyEnd.elements.isEmpty)
        guard case .complete = emptyEnd.continuation else { throw TestFailure.unexpectedResponse }
    }

    @Test func explicitPartialPathRankingPreservesAlternatives() throws {
        guard case .discovery(.matches(let result, _)) = actor.respond(to: .discovery(.match(.init(components: ["name"]), page: all))) else {
            throw TestFailure.unexpectedResponse
        }
        #expect(result.elements.first?.declaration.declaration.path == [.property("name")])
        let items: SBJDeclarationPath = [.property("pantryByID"), .member, .dictionaryValue, .property("name")]
        let other: SBJDeclarationPath = [.property("pantryByKey"), .member, .dictionaryValue, .property("name")]
        let first = try #require(result.elements.first { $0.declaration.declaration.path == items })
        let second = try #require(result.elements.first { $0.declaration.declaration.path == other })
        #expect(first.score == second.score)
        #expect(first.declaration.id != second.declaration.id)
        guard case .discovery(.matches(let branch, _)) = actor.respond(to: .discovery(.match(.init(components: ["pantryByID", "name"]), page: all))) else {
            throw TestFailure.unexpectedResponse
        }
        #expect(branch.elements.map { $0.declaration.declaration.path } == [items])
        guard case .discovery(.matches(let named, let unrecognized)) = actor.respond(to: .discovery(.match(.init(components: ["Finishing ingredient", "not-a-declared-key"]), page: all))) else {
            throw TestFailure.unexpectedResponse
        }
        #expect(unrecognized == ["not-a-declared-key"])
        #expect(named.elements.first?.declaration.declaration.path == [.property("garnish")])
        #expect(named.elements.first?.primaryPath == ["Finishing ingredient"])
        for text in ["Topping", "What is my recipe name?"] {
            guard case .discovery(.matches(let noMatches, let unknown)) = actor.respond(to: .discovery(.match(.init(components: [text]), page: all))) else {
                throw TestFailure.unexpectedResponse
            }
            #expect(noMatches.elements.isEmpty)
            #expect(unknown == [text])
        }
    }

    @Test func scalarRootAndUnsupportedRuntimeRequests() throws {
        let scalar = SBJSchemaActor(type: Int.self, options: .all, maximumDepth: 64)
        let roots = try declarations(scalar.respond(to: .discovery(.roots(all))))
        #expect(roots.elements.count == 1)
        #expect(roots.elements.first?.declaration.path.isEmpty == true)
        let root = try #require(roots.elements.first)
        #expect(ObjectIdentifier(root.declaration.declaredType) == ObjectIdentifier(Int.self))
        let target = SBJInstanceAddress(declaration: [], identityPath: [],
                                        observedAt: .init(documentID: "unavailable", revision: 0), isPositional: false)
        let requests: [SBJSchemaRequest] = [
            .read(.init(selection: .declaration(.path([]), members: []), projection: .value, page: all)),
            .selection(.resolve(.declaration(.path([]), members: []), page: all)),
            .execute(.value(target, .assign(.signed(1))))
        ]
        for request in requests {
            guard case .failure(.unsupportedOperation) = scalar.respond(to: request) else { throw TestFailure.unexpectedResponse }
        }
    }

    @Test func truncationIsNotAbsence() throws {
        let limited = SBJSchemaActor(type: SBJStructureSampleModel.self, options: .all, maximumDepth: 1)
        let children = try declarations(limited.respond(to: .discovery(.children(.path([.property("ingredients")]), page: all))))
        #expect(children.elements.isEmpty)
        #expect(children.total == nil)
        guard case .truncated = children.continuation else { throw TestFailure.unexpectedResponse }
        let request = SBJSchemaRequest.discovery(.inspect(.init(address: .path([.property("ingredients"), .member, .property("name")]), facets: [.structure])))
        guard case .failure(.resourceLimit) = limited.respond(to: request) else { throw TestFailure.unexpectedResponse }
        let recursive = SBJSchemaActor(type: SBJStructureSampleRecursiveChoice.self, options: .all, maximumDepth: 64)
        let result = try declarations(recursive.respond(to: .discovery(.descendants(.path([]), page: all))))
        #expect(result.elements.contains { $0.declaration.truncated })
        guard case .truncated = result.continuation else { throw TestFailure.unexpectedResponse }
    }
}

#endif
