import Foundation
import SBJStructure
import SBJLocalization

/// Live extension of the static source. One synchronous, main-actor exchange
/// reads one host revision. Neither the metatype-only source nor projection
/// receives the document. No inference or mutation is performed here.
@MainActor
final class SBJRuntimeSchemaActor<Root> {
    private var pending: Pending?
    private var pendingCommand: (proposal: SBJSchemaProposal, request: SBJAICommandRequest)?
    private let commandLifecycle: SBJCommandLifecycle
    var commandAcknowledged: (@MainActor (UUID, SBJAICommandAcknowledgment) -> Void)? { get { commandLifecycle.observer } set { commandLifecycle.observer = newValue } }
    private var committing = false
    private struct Pending {
        let proposal: SBJSchemaProposal
        let original: Root
        let candidate: Root
        let changes: [SBJSchemaChange]
    }
    private let source: SBJSchemaActor
    private let host: SBJAIHost<Root>
    private var references: [String: SBJInstanceAddress] = [:]
    private var referenceIDs: [SBJInstanceAddress: String] = [:]
    private var referenceRevision: SBJDocumentRevision?
    // A structural work bound, not a model token budget. Never report a
    // complete page or unique selection from a truncated candidate search.
    private let resolutionLimit = 10_000
    private let evidenceByteLimit: Int

    init(source: SBJSchemaActor, host: SBJAIHost<Root>) {
        self.source = source
        self.host = host
        commandLifecycle = SBJCommandLifecycle()
        evidenceByteLimit = 256 * 1024
    }

    init(source: SBJSchemaActor, host: SBJAIHost<Root>, evidenceByteLimit: Int) {
        self.source = source
        self.host = host
        commandLifecycle = SBJCommandLifecycle()
        self.evidenceByteLimit = evidenceByteLimit
    }

    init(source: SBJSchemaActor, host: SBJAIHost<Root>, commandLifecycle: SBJCommandLifecycle) {
        self.source = source
        self.host = host
        self.commandLifecycle = commandLifecycle
        evidenceByteLimit = 256 * 1024
    }

    func respond(to request: SBJSchemaRequest) -> SBJSchemaResponse {
        switch request {
        case .discovery: return source.respond(to: request)
        case .execute: break
        case .selection, .read: break
        }
        guard host.supportsRuntimeAccess, let schemaType = host.schemaType,
              ObjectIdentifier(schemaType) == ObjectIdentifier(source.catalog.rootType) else { return .failure(.unsupportedOperation) }
        guard let document = host.readDocument() else {
            references.removeAll()
            referenceIDs.removeAll()
            referenceRevision = nil
            return .failure(.unavailable)
        }
        let revision = SBJDocumentRevision(documentID: document.id, revision: document.revision)
        if referenceRevision != revision {
            references.removeAll()
            referenceIDs.removeAll()
            referenceRevision = revision
        }
        let context = Context(document: document, revision: revision)
        do {
            switch request {
            case .discovery: return source.respond(to: request)
            case .selection(let selection): return .selection(try select(selection, context: context))
            case .read(let read): return .read(try readValues(read, context: context))
            case .execute(.method(let invocation)) where invocation.intent == .calculate: return .execution(try calculate(invocation, context: context))
            case .execute(.method(let invocation)) where invocation.intent == .command: return .execution(try stageCommand(invocation, context: context))
            case .execute(let operation): return .execution(try stage(operation, context: context))
            }
        } catch let failure as SBJSchemaFailure {
            return .failure(failure)
        } catch {
            return .failure(.validationFailed([.init(address: nil, code: "structuralExecution", description: String(describing: error))]))
        }
    }

    private struct Context {
        let document: SBJAIDocument<Root>
        let revision: SBJDocumentRevision
    }

    private typealias Occurrence = SBJStructuralSemanticOccurrence
    private typealias Member = SBJStructuralSemanticMember

    private func address(_ occurrence: Occurrence, context: Context) -> SBJInstanceAddress {
        .init(declaration: occurrence.declarationPath, identityPath: occurrence.identityPath,
              observedAt: context.revision, isPositional: occurrence.isPositional)
    }

    private func issue(_ occurrence: Occurrence, context: Context) throws -> SBJResolvedReference {
        let address = address(occurrence, context: context)
        if let existing = referenceIDs[address] {
            return .init(address: address, referenceID: existing)
        }
        guard references.count < resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
        let id = UUID().uuidString
        references[id] = address
        referenceIDs[address] = id
        return .init(address: address, referenceID: id)
    }

    private func checkedReference(_ reference: SBJResolvedReference, context: Context) throws -> Occurrence {
        // A reused key or index does not prove continuity. Until the host has
        // an explicit continuity contract, even stable IDs expire on revision.
        guard reference.address.observedAt == context.revision,
              references[reference.referenceID] == reference.address else {
            throw SBJSchemaFailure.staleReference(reference)
        }
        return try exact(reference.address, context: context)
    }

    private func declaration(_ path: SBJDeclarationPath) throws -> SBJStructuralSemanticDeclaration {
        guard let declaration = source.catalog.declarations.first(where: { $0.path == path }) else {
            if source.catalog.declarations.contains(where: { $0.truncated && path.starts(with: $0.path) }) {
                throw SBJSchemaFailure.resourceLimit
            }
            throw SBJSchemaFailure.unknownDeclaration(.path(path))
        }
        return declaration
    }

    private func resolve(_ path: SBJDeclarationPath, context: Context,
                         matching: (Member) -> Bool) throws -> [Occurrence] {
        _ = try declaration(path)
        let result = source.catalog.resolve(in: context.document.content, path: path,
                                            limit: resolutionLimit, matchingMember: matching)
        guard !result.truncated else { throw SBJSchemaFailure.resourceLimit }
        return result.occurrences
    }

    private func resolve(_ path: SBJDeclarationPath, context: Context, chains: Set<[String]>) throws -> [Occurrence] {
        let slots = path.indices.filter { path[$0] == .member }
        var allowed: [Int: Set<String>] = [:]
        for chain in chains {
            for (step, location) in zip(slots, chain) { allowed[step, default: []].insert(location) }
        }
        return try resolve(path, context: context) { member in
            guard member.declarationPath.last == .member,
                  let locations = allowed[member.declarationPath.count - 1] else { return true }
            return locations.contains(member.location)
        }
    }

    private func resolve(_ path: SBJDeclarationPath, under parent: Occurrence, context: Context) throws -> [Occurrence] {
        try resolve(path, context: context) { member in
            guard let selected = parent.members.first(where: { $0.declarationPath == member.declarationPath }) else { return true }
            return selected.identity == member.identity && selected.location == member.location
        }.filter { $0.identityPath.starts(with: parent.identityPath) }
    }

    private func exact(_ target: SBJInstanceAddress, context: Context) throws -> Occurrence {
        guard target.observedAt == context.revision else {
            throw SBJSchemaFailure.staleRevision(expected: target.observedAt, actual: context.revision)
        }
        let identities = Set(target.identityPath)
        let occurrences = try resolve(target.declaration, context: context) { member in
            member.declarationPath.last != .member || identities.contains(member.identity)
        }
        let matches = occurrences.filter { $0.identityPath == target.identityPath }
        guard matches.count == 1, let occurrence = matches.first,
              occurrence.isPositional == target.isPositional else {
            throw SBJSchemaFailure.unresolvedAddress(target)
        }
        return occurrence
    }

    private func page<Element: Sendable>(_ values: [Element], request: SBJSchemaPageRequest) throws -> SBJSchemaPage<Element> {
        guard request.offset >= 0, request.offset <= values.count, request.limit > 0 else {
            throw SBJSchemaFailure.invalidPagination(request)
        }
        let end = request.offset + min(request.limit, values.count - request.offset)
        return .init(elements: Array(values[request.offset..<end]), offset: request.offset, total: values.count,
                     continuation: end < values.count ? .next(offset: end) : .complete)
    }

    private func memberPath(for step: Int, in path: SBJDeclarationPath) -> SBJDeclarationPath {
        var result = Array(path.prefix(step + 1))
        // A dictionary's member slot is virtual: use its value declaration for
        // identity and title discovery, even when selecting a key projection.
        if path.indices.contains(step + 1), path[step + 1] == .dictionaryKey || path[step + 1] == .dictionaryValue {
            result.append(.dictionaryValue)
        }
        return result
    }

    private func member(_ occurrence: Occurrence, at step: Int, in path: SBJDeclarationPath) -> Member? {
        let prefix = Array(path.prefix(step + 1))
        return occurrence.members.first { $0.declarationPath == prefix }
    }

    private func memberChain(_ occurrence: Occurrence, through step: Int) -> [String] {
        occurrence.members.filter { $0.declarationPath.last == .member && $0.declarationPath.count <= step + 1 }.map(\.location)
    }

    private func matches(_ selector: SBJMemberSelector, member: Member, occurrence: Occurrence,
                         context: Context) throws -> Bool {
        switch selector {
        case .all: return true
        case .identity(let identity): return member.identity == identity
        case .title(let title): return !title.isEmpty && member.title == title
        case .ordinal(let ordinal): return ordinal >= 0 && member.location == "index:\(ordinal)"
        case .dictionaryKey(let key): return member.dictionaryKey.flatMap { SBJSchemaValue.read($0, options: source.catalog.options) } == key
        case .fieldEquals(let path, let expected):
            return try field(path, occurrence: occurrence, context: context) == expected
        case .fieldContains(let path, let literal):
            guard !literal.isEmpty, case .text(let value)? = try field(path, occurrence: occurrence, context: context) else { return false }
            return value.range(of: literal, options: .literal) != nil
        }
    }

    private func field(_ relative: SBJDeclarationPath, occurrence: Occurrence, context: Context) throws -> SBJSchemaValue? {
        guard !relative.contains(.member) else { throw SBJSchemaFailure.invalidSelection("A field predicate requires one explicit relative leaf.") }
        let path = occurrence.declarationPath + relative
        let declared = try declaration(path)
        guard declared.kind == .leaf || declared.isAtomic else {
            throw SBJSchemaFailure.invalidSelection("A field predicate requires a leaf declaration.")
        }
        let matches = try resolve(path, under: occurrence, context: context)
        guard matches.count <= 1 else { throw SBJSchemaFailure.invalidSelection("Field predicate is not unique.") }
        return matches.first.flatMap { SBJSchemaValue.read($0.value, options: source.catalog.options) }
    }

    /// Bind explicit selectors in outer-to-inner order. Uniqueness is checked
    /// at the member slot, not after reading a possibly absent descendant.
    private func selected(_ selection: SBJStructuralSelection, context: Context) throws -> [Occurrence] {
        let occurrences = try selectOccurrences(selection, context: context)
        let addresses = occurrences.map { address($0, context: context) }
        guard Set(addresses).count == occurrences.count else {
            throw SBJSchemaFailure.invalidSelection("The selection contains repeated or nonunique concrete identities.")
        }
        return occurrences
    }

    private func selectOccurrences(_ selection: SBJStructuralSelection, context: Context) throws -> [Occurrence] {
        switch selection {
        case .instances(let addresses):
            guard addresses.count <= resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
            return try addresses.map { try exact($0, context: context) }
        case .references(let references):
            guard references.count <= resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
            return try references.map { try checkedReference($0, context: context) }
        case .declaration(let target, let selections):
            if case .path(let requested) = target { _ = try declaration(requested) }
            guard let path = source.declarationPath(for: target) else { throw SBJSchemaFailure.unknownDeclaration(target) }
            let slots = path.indices.filter { path[$0] == .member }
            let groups = Dictionary(grouping: selections, by: \.stepIndex)
            guard groups.keys.allSatisfy({ slots.contains($0) }), groups.values.allSatisfy({ $0.count == 1 }) else {
                throw SBJSchemaFailure.invalidSelection("Each selector must bind one distinct canonical member step.")
            }
            var chains: Set<[String]> = [[]]
            for step in slots {
                let prefix = memberPath(for: step, in: path)
                let parentPath = Array(path.prefix(step))
                let parents = try resolve(parentPath, context: context, chains: chains).filter {
                    chains.contains(memberChain($0, through: step - 1))
                }
                guard !parents.isEmpty else { try reportAbsent(parentPath, context: context, chains: chains); return [] }
                guard let selector = groups[step]?.first?.selector else {
                    // A single concrete parent can be enumerated without inventing a selector.
                    guard parents.count == 1, let parent = parents.first else {
                        throw SBJSchemaFailure.invalidSelection("An explicit selector is required for each collection layer.")
                    }
                    let parentAddress = address(parent, context: context)
                    let available = try enumerate(parentAddress, request: .init(offset: 0, limit: 50), context: context)
                    throw SBJSchemaFailure.memberRequired(.init(action: .insert, declaration: target, stepIndex: step, available: available))
                }
                let candidates = try resolve(prefix, context: context, chains: chains).filter {
                    chains.contains(memberChain($0, through: step - 1))
                }
                let matched = try candidates.filter { candidate in
                    guard let selectedMember = member(candidate, at: step, in: path) else { return false }
                    return try matches(selector, member: selectedMember, occurrence: candidate, context: context)
                }
                if case .all = selector {} else {
                    // A literal selector cannot silently select two same-title
                    // members of the same parent. An explicit field predicate
                    // is also a singular selector until an all-matching case exists.
                    let perParent = Dictionary(grouping: matched) { memberChain($0, through: step - 1) }
                    let ambiguous = matched.filter { (perParent[memberChain($0, through: step - 1)]?.count ?? 0) > 1 }
                    if !ambiguous.isEmpty {
                        let distinct = Set(ambiguous.map { address($0, context: context) })
                        guard distinct.count == ambiguous.count else {
                            throw SBJSchemaFailure.invalidSelection("Matching members have nonunique structural identities.")
                        }
                        let refs = try ambiguous.map { try issue($0, context: context) }
                        throw SBJSchemaFailure.ambiguousSelection(try page(refs, request: .init(offset: 0, limit: 50)))
                    }
                    let matchedParents = Set(matched.map { memberChain($0, through: step - 1) })
                    let unmatched = parents.filter { !matchedParents.contains(memberChain($0, through: step - 1)) }
                    if !unmatched.isEmpty {
                        if parents.count == 1, let parent = parents.first {
                            let available = try enumerate(address(parent, context: context), request: .init(offset: 0, limit: 50), context: context)
                            throw SBJSchemaFailure.memberRequired(.init(action: .replace, declaration: target, stepIndex: step, available: available))
                        }
                        throw SBJSchemaFailure.invalidSelection("At least one selected parent has no matching member.")
                    }
                }
                chains = Set(matched.map { memberChain($0, through: step) })
                if chains.isEmpty { return [] }
            }
            let values = try resolve(path, context: context, chains: chains).filter { chains.contains(memberChain($0, through: path.count - 1)) }
            if values.isEmpty { try reportAbsent(path, context: context, chains: chains) }
            // Do not report a complete read if an explicitly selected branch
            // disappeared under an unset optional or inactive enum payload.
            let returned = Set(values.map { memberChain($0, through: path.count - 1) })
            guard returned == chains else {
                throw SBJSchemaFailure.runtimeState(declaration: .path(path), state: .missing)
            }
            return values
        }
    }

    private func reportAbsent(_ path: SBJDeclarationPath, context: Context, chains: Set<[String]>) throws {
        for index in path.indices {
            let parent = Array(path.prefix(index))
            switch path[index] {
            case .optionalMember:
                let values = try resolve(parent, context: context, chains: chains).filter { occurrence in
                    chains.contains { $0.starts(with: memberChain(occurrence, through: index - 1)) }
                }
                if !values.isEmpty, values.allSatisfy({ SBJStructuralType.optionalPresence(of: $0.value) == .notSet }) {
                    throw SBJSchemaFailure.runtimeState(declaration: .path(path), state: .unset)
                }
            case .enumPayload(let name, _):
                let values = try resolve(parent, context: context, chains: chains).filter { occurrence in
                    chains.contains { $0.starts(with: memberChain(occurrence, through: index - 1)) }
                }
                if !values.isEmpty, values.allSatisfy({ ($0.value as? any SBJStructuredEnum).map { $0.sbjCaseName != name } == true }) {
                    throw SBJSchemaFailure.runtimeState(declaration: .path(path), state: .inactive)
                }
            default: break
            }
        }
        throw SBJSchemaFailure.runtimeState(declaration: .path(path), state: .missing)
    }

    private func enumerate(_ target: SBJInstanceAddress, request: SBJSchemaPageRequest, context: Context) throws -> SBJMemberPage {
        let parent = try exact(target, context: context)
        let declared = try declaration(target.declaration)
        let suffix: SBJDeclarationPath
        switch declared.kind {
        case .array, .set: suffix = [.member]
        case .dictionary: suffix = [.member, .dictionaryValue]
        case .optional: suffix = [.optionalMember]
        default: throw SBJSchemaFailure.unsupportedOperation
        }
        guard !declared.isAtomic else { throw SBJSchemaFailure.unsupportedOperation }
        let path = target.declaration + suffix
        let values = try resolve(path, under: parent, context: context)
        let counts = Dictionary(grouping: values, by: \.identityPath)
        let members = values.compactMap { occurrence -> SBJRuntimeMember? in
            guard counts[occurrence.identityPath]?.count == 1,
                  let member = occurrence.members.last else { return nil }
            let ordinal: Int?
            if declared.kind == .array, member.location.hasPrefix("index:") { ordinal = Int(member.location.dropFirst(6)) }
            else { ordinal = nil }
            return .init(address: address(occurrence, context: context), identity: member.identity,
                         title: member.title.isEmpty ? nil : member.title, ordinal: ordinal,
                         dictionaryKey: member.dictionaryKey.flatMap { SBJSchemaValue.read($0, options: source.catalog.options) })
        }
        return .init(collection: target, members: try page(members, request: request), unaddressableCount: values.count - members.count)
    }

    private func select(_ request: SBJSelectionRequest, context: Context) throws -> SBJSelectionResult {
        switch request {
        case .enumerate(let target, let request): return .members(try enumerate(target, request: request, context: context))
        case .resolve(let selection, let request):
            let occurrences = try selected(selection, context: context)
            // Issue only the returned page, not every candidate in a large collection.
            let bounds = try page(Array(occurrences.indices), request: request)
            let refs = try bounds.elements.map { try issue(occurrences[$0], context: context) }
            let continuation: SBJSchemaPage<SBJResolvedReference>.Continuation
            switch bounds.continuation { case .complete: continuation = .complete; case .next(let offset): continuation = .next(offset: offset); case .truncated: continuation = .truncated }
            return .resolved(.init(elements: refs, offset: bounds.offset, total: bounds.total, continuation: continuation))
        case .revalidate(let reference):
            _ = try checkedReference(reference, context: context)
            return .revalidated(reference)
        case .history(let delivered, let request):
            // Listing does not assert a current property value. Exact selection
            // and unique occurrence checks still run on every subsequent use.
            guard delivered.count <= resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
            let current = delivered.filter {
                $0.address.observedAt == context.revision && references[$0.referenceID] == $0.address
            }
            return .history(try page(current, request: request), expired: delivered.count - current.count)
        }
    }

    private func readValues(_ request: SBJReadRequest, context: Context) throws -> SBJSchemaPage<SBJReadEvidence> {
        let occurrences = try selected(request.selection, context: context)
        var budget = SBJRuntimeEvidenceBudget(nodes: resolutionLimit, bytes: evidenceByteLimit)
        if case .children = request.projection {
            guard occurrences.count == 1, let parent = occurrences.first else {
                throw SBJSchemaFailure.invalidSelection("A child page requires one concrete parent.")
            }
            let evidence = try read(parent, projection: .children, request: request.page, context: context, budget: &budget)
            return .init(elements: [evidence], offset: 0, total: 1, continuation: .complete)
        }
        var plan: [Occurrence] = []
        let projection: SBJReadProjection
        if case .properties(let relativePaths) = request.projection {
            guard !relativePaths.isEmpty, Set(relativePaths).count == relativePaths.count else {
                throw SBJSchemaFailure.invalidSelection("Explicit distinct property paths are required.")
            }
            projection = .value
            for occurrence in occurrences {
                for relative in relativePaths {
                    guard !relative.contains(.member) else { throw SBJSchemaFailure.invalidSelection("Nested member selection requires an explicit request.") }
                    let path = occurrence.declarationPath + relative
                    let values = try resolve(path, under: occurrence, context: context)
                    guard values.count == 1, let value = values.first else {
                        try reportAbsent(path, context: context, chains: [memberChain(occurrence, through: occurrence.declarationPath.count - 1)])
                        throw SBJSchemaFailure.runtimeState(declaration: .path(path), state: .missing)
                    }
                    plan.append(value)
                    guard plan.count <= resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
                }
            }
        } else {
            projection = request.projection
            plan = occurrences
        }
        let bounds = try page(Array(plan.indices), request: request.page)
        let evidence = try bounds.elements.map { try read(plan[$0], projection: projection, request: request.page, context: context, budget: &budget) }
        let continuation: SBJSchemaPage<SBJReadEvidence>.Continuation
        switch bounds.continuation { case .complete: continuation = .complete; case .next(let offset): continuation = .next(offset: offset); case .truncated: continuation = .truncated }
        return .init(elements: evidence, offset: bounds.offset, total: bounds.total, continuation: continuation)
    }

    private func read(_ occurrence: Occurrence, projection: SBJReadProjection,
                      request: SBJSchemaPageRequest, context: Context, budget: inout SBJRuntimeEvidenceBudget) throws -> SBJReadEvidence {
        let target = address(occurrence, context: context)
        let declared = try declaration(target.declaration)
        let count = occurrence.collectionCount
        let presence = SBJStructuralType.optionalPresence(of: occurrence.value)
        let state: SBJRuntimeState? = presence == .notSet ? .unset : (count == 0 ? .empty : nil)
        let content: SBJReadContent
        switch projection {
        case .value:
            if let value = try SBJSchemaValue.readBounded(occurrence.value, options: source.catalog.options, budget: &budget) { content = .value(value) }
            else { content = .unavailable }
        case .description:
            var description: [String: SBJSchemaValue] = ["title": .text(declared.title), "type": .text(declared.typeName),
                                                        "aliases": .array(declared.aliases.map(SBJSchemaValue.text))]
            if let summary = declared.nomenclature?.summary { description["summary"] = .text(summary) }
            if let details = declared.nomenclature?.details { description["details"] = .text(details) }
            if let atomic = occurrence.value as? any SBJAtomicStructuralValue { description["presentation"] = .text(atomic.presentedValue) }
            guard let bounded = try SBJSchemaValue.object(description).bounded(using: &budget) else { throw SBJSchemaFailure.resourceLimit }
            content = .description(bounded)
        case .count:
            content = count.map(SBJReadContent.count) ?? .unavailable
        case .presence:
            content = presence == .notOptional ? .unavailable : .presence(presence == .set)
        case .children:
            if count != nil {
                let memberPage = try enumerate(target, request: request, context: context)
                let members = memberPage.members
                let continuation: SBJSchemaPage<SBJReadChild>.Continuation
                switch members.continuation { case .complete: continuation = memberPage.unaddressableCount > 0 ? .truncated : .complete; case .next(let offset): continuation = .next(offset: offset); case .truncated: continuation = .truncated }
                content = .children(.init(elements: members.elements.map(SBJReadChild.member), offset: members.offset, total: memberPage.unaddressableCount > 0 ? nil : members.total, continuation: continuation))
            } else {
                let children = source.catalog.declarations.filter { $0.path.count == target.declaration.count + 1 && $0.path.starts(with: target.declaration) }
                let fields: [SBJReadChild] = children.compactMap { child in
                    if case .enumPayload(let caseName, _)? = child.path.last,
                       (occurrence.value as? any SBJStructuredEnum)?.sbjCaseName != caseName { return nil }
                    return .field(.path(child.path), title: child.title)
                }
                content = .children(try page(fields, request: request))
            }
        case .properties: throw SBJSchemaFailure.unsupportedOperation
        }
        return .init(address: target, title: occurrence.displayPath.last ?? declared.title, content: content,
                     state: state, collectionCount: count, isWritable: host.supportsCommit && context.document.allowsEditing && occurrence.isWritable)
    }

    private func calculate(_ invocation: SBJMethodInvocation, context: Context) throws -> SBJExecutionResult {
        guard case .calculate = invocation.intent else { throw SBJSchemaFailure.unsupportedOperation }
        let receiver = try exact(invocation.receiver, context: context)
        let candidates = source.catalog.methods(at: receiver.declarationPath).filter { $0.definition.identifier == invocation.method }
        guard candidates.count == 1, let method = candidates.first, method.definition.effect == .calculation,
              method.definition.returnsValue else { throw SBJSchemaFailure.unsupportedOperation }
        guard host.permitsCalculation(method) else { throw SBJSchemaFailure.unauthorized }
        let parameters = method.definition.parameters
        guard invocation.arguments.count == parameters.count else {
            throw SBJSchemaFailure.invalidArgument(index: min(invocation.arguments.count, parameters.count), expectedType: "\(parameters.count) explicit arguments", diagnostic: "Argument count mismatch.")
        }
        let arguments = try zip(invocation.arguments, parameters).enumerated().map { index, pair -> Any in
            guard let value = pair.0.swiftOperand(as: pair.1.valueType) else {
                throw SBJSchemaFailure.invalidArgument(index: index, expectedType: String(reflecting: pair.1.valueType), diagnostic: "Unsupported or incompatible typed operand.")
            }
            return value
        }
        // Reuse the existing checked, detached structural invocation. Its
        // comparison and invariant checks reject a calculation that changes state.
        func apply<Value: SBJStructured>(_ root: Value) throws -> Any {
            let isolation = SBJStructuralIsolation<Value> { value in
                guard let original = value as? Root, let copy = try context.document.isolation.snapshot(of: original) as? Value else {
                    throw SBJSchemaFailure.unsupportedOperation
                }
                return copy
            }
            return try source.catalog.invokingIsolated(method: method, in: root, arguments: arguments,
                isolation: isolation, options: source.catalog.options) { member in
                    receiver.members.contains { $0.declarationPath == member.declarationPath && $0.identity == member.identity && $0.location == member.location }
                }.value
        }
        guard let structured = context.document.content as? any SBJStructured else { throw SBJSchemaFailure.unsupportedOperation }
        let result = try apply(structured)
        let actual = host.readDocument().map { SBJDocumentRevision(documentID: $0.id, revision: $0.revision) }
        guard actual == context.revision else {
            throw SBJSchemaFailure.staleRevision(expected: context.revision, actual: actual)
        }
        var budget = SBJRuntimeEvidenceBudget(nodes: resolutionLimit, bytes: evidenceByteLimit)
        guard let value = try SBJSchemaValue.readBounded(result, options: source.catalog.options, budget: &budget) else { throw SBJSchemaFailure.unavailable }
        return .calculation(.init(receiver: invocation.receiver, method: invocation.method, value: value))
    }
}


extension SBJRuntimeSchemaActor {
    var pendingReview: SBJAIReview? {
        if let command = pendingCommand { return .init(id: command.request.id, content: .command(command.request)) }
        return pending.map { review(for: $0.proposal) }
    }

    private func review(for proposal: SBJSchemaProposal) -> SBJAIReview {
        guard case .document(let changes) = proposal.content else { preconditionFailure("Document proposal required") }
        return .init(id: proposal.id, content: .document(changes.map {
            .init(address: String(describing: $0.address.declaration) + " " + $0.address.identityPath.joined(separator: "/"),
                  before: $0.before.map { String(reflecting: $0) }, after: $0.after.map { String(reflecting: $0) })
        }))
    }

    func discardProposal() { pending = nil; pendingCommand = nil }

    func invalidateRuntime() {
        discardProposal()
        references.removeAll()
        referenceIDs.removeAll()
        referenceRevision = nil
    }

    func resolveReview(_ id: UUID, decision: SBJAIReviewDecision) throws -> SBJSchemaExecutionReceipt {
        if !committing, let staged = pendingCommand, staged.request.id == id {
            pendingCommand = nil
            if case .reject = decision { return .init(proposalID: id, disposition: .rejected) }
            committing = true
            defer { committing = false }
            return try dispatchCommand(staged.request, proposal: staged.proposal)
        }
        guard !committing, let staged = pending, staged.proposal.id == id else { throw SBJSchemaFailure.unauthorized }
        pending = nil // Consume before invoking any host code, including failing commits.
        if case .reject = decision { return .init(proposalID: id, disposition: .rejected) }
        committing = true
        defer { committing = false }
        let current = host.readDocument()
        let revision = current.map { SBJDocumentRevision(documentID: $0.id, revision: $0.revision) }
        guard let current, revision == staged.proposal.basedOn else {
            throw SBJSchemaFailure.staleRevision(expected: staged.proposal.basedOn, actual: revision)
        }
        guard SBJStructuralCompare.equals(current.content, staged.original), current.allowsEditing, host.mutationEnabled,
              host.authorizeMutation(review(for: staged.proposal)) != .prohibited else { throw SBJSchemaFailure.unauthorized }
        for operation in staged.proposal.operations {
            if case .method(let invocation) = operation {
                guard let method = source.catalog.methods(at: invocation.receiver.declaration).first(where: { $0.definition.identifier == invocation.method }), host.permitsMutation(method) else { throw SBJSchemaFailure.unauthorized }
            }
        }
        try SBJInvariantCheck.validate(staged.candidate, at: .root)
        try host.commitCandidate(staged.candidate, expected: current)
        guard let updated = host.readDocument(), updated.id == current.id, updated.revision != current.revision, SBJStructuralCompare.equals(updated.content, staged.candidate) else { throw SBJSchemaFailure.validationFailed([.init(address: nil, code: "commitUnverified", description: "Host accepted commit but resulting document could not be verified. Do not retry automatically.")]) }
        let actualChanges = try documentChanges(before: staged.original, after: updated.content, revision: staged.proposal.basedOn)
        return .init(proposalID: id, disposition: .committed(.init(documentID: updated.id, revision: updated.revision)), changes: actualChanges)
    }

    private func stage(_ request: SBJExecutionRequest, context: Context) throws -> SBJExecutionResult {
        guard pending == nil, pendingCommand == nil, !committing, host.mutationEnabled, context.document.allowsEditing else { throw SBJSchemaFailure.unauthorized }
        let operations: [SBJExecutionRequest]
        if case .transaction(let items) = request { operations = items } else { operations = [request] }
        guard !operations.isEmpty, operations.count <= 64 else { throw SBJSchemaFailure.resourceLimit }
        let original = try context.document.isolation.snapshot(of: context.document.content)
        var candidate = try context.document.isolation.snapshot(of: original)
        var priorTargets: [SBJDeclarationPath] = []
        var invokedMutationMethod = false
        for operation in operations {
            let target: SBJInstanceAddress
            switch operation {
            case .value(let address, _), .collection(let address, _): target = address
            case .method(let invocation): target = invocation.receiver
            case .transaction: throw SBJSchemaFailure.unsupportedOperation
            }
            let originalOccurrence = try exact(target, context: context)
            // A preceding write to a disjoint declaration cannot move or
            // replace this member through a structural collection operation.
            // Mutation methods may have indirect effects, so remain conservative.
            let boundary = target.declaration.firstIndex(where: { step in
                switch step {
                case .member, .optionalMember, .enumPayload: true
                default: false
                }
            }).map { Array(target.declaration.prefix($0)) }
            func touched(_ path: SBJDeclarationPath) -> Bool {
                invokedMutationMethod || priorTargets.contains { $0.starts(with: path) || path.starts(with: $0) }
            }
            if let boundary, touched(boundary) {
                throw SBJSchemaFailure.invalidSelection("Earlier operation may have changed target identity; resolve in a separate proposal.")
            }
            let stagedDocument = SBJAIDocument(id: context.document.id, revision: context.document.revision, content: candidate, isolation: context.document.isolation, allowsEditing: true)
            let stagedContext = Context(document: stagedDocument, revision: context.revision)
            let occurrence = try exact(target, context: stagedContext)
            if !priorTargets.isEmpty, boundary != nil {
                guard originalOccurrence.locationPath == occurrence.locationPath,
                      SBJStructuralCompare.equals(originalOccurrence.value, occurrence.value) else {
                    throw SBJSchemaFailure.invalidSelection("Earlier operation changed the selected member; resolve in a separate proposal.")
                }
            }
            guard occurrence.isWritable, let location = occurrence.locationPath else { throw SBJSchemaFailure.unauthorized }
            switch operation {
            case .value(_, let transformation):
                let replacement = try transformation.applying(to: occurrence.value)
                candidate = try SBJStructuralMutation.replacing(candidate, at: location[...], with: replacement)
            case .collection(_, let transformation):
                if touched(target.declaration) || (!priorTargets.isEmpty && !SBJStructuralCompare.equals(originalOccurrence.value, occurrence.value)) {
                    switch transformation {
                    case .remove, .replace, .move, .duplicate, .replaceMember, .removeMember:
                        throw SBJSchemaFailure.invalidSelection("Earlier operation may have changed collection member identity.")
                    default: break
                    }
                }
                let replacement = try collectionReplacement(transformation, occurrence: occurrence, context: stagedContext)
                candidate = try SBJStructuralMutation.replacing(candidate, at: location[...], with: replacement)
            case .method(let invocation):
                let methods = source.catalog.methods(at: target.declaration).filter { $0.definition.identifier == invocation.method }
                guard invocation.intent == .propose, methods.count == 1, let method = methods.first, method.definition.effect == .documentMutation, host.permitsMutation(method), invocation.arguments.count == method.definition.parameters.count else { throw SBJSchemaFailure.unauthorized }
                let arguments = try zip(invocation.arguments, method.definition.parameters).map { value, parameter in
                    guard let operand = value.swiftOperand(as: parameter.valueType) else { throw SBJSchemaFailure.unsupportedOperation }; return operand
                }
                func invoke<T: SBJStructured>(_ root: T) throws -> Root {
                    let isolation = SBJStructuralIsolation<T> { value in
                        guard let typed = value as? Root, let detached = try context.document.isolation.snapshot(of: typed) as? T else { throw SBJSchemaFailure.unsupportedOperation }; return detached
                    }
                    let result = try source.catalog.invokingIsolated(method: method, in: root, arguments: arguments, isolation: isolation, options: source.catalog.options) { member in
                        occurrence.members.contains { $0.declarationPath == member.declarationPath && $0.identity == member.identity && $0.location == member.location }
                    }
                    guard let updated = result.receiver as? Root else { throw SBJSchemaFailure.unsupportedOperation }; return updated
                }
                guard let root = candidate as? any SBJStructured else { throw SBJSchemaFailure.unsupportedOperation }
                candidate = try invoke(root)
                invokedMutationMethod = true
            case .transaction: throw SBJSchemaFailure.unsupportedOperation
            }
            priorTargets.append(target.declaration)
        }
        try SBJInvariantCheck.validate(candidate, at: .root)
        let changes = try documentChanges(before: original, after: candidate, revision: context.revision)
        guard !changes.isEmpty else { throw SBJSchemaFailure.invalidSelection("No observable changes") }
        let proposal = SBJSchemaProposal(id: UUID(), basedOn: context.revision, content: .document(changes), operations: operations)
        let policy = host.authorizeMutation(review(for: proposal))
        guard policy != .prohibited else { throw SBJSchemaFailure.unauthorized }
        let actual = host.readDocument().map { SBJDocumentRevision(documentID: $0.id, revision: $0.revision) }
        guard actual == context.revision else { throw SBJSchemaFailure.staleRevision(expected: context.revision, actual: actual) }
        pending = .init(proposal: proposal, original: original, candidate: candidate, changes: changes)
        if policy == .automatic { return .receipt(try resolveReview(proposal.id, decision: .approve)) }
        return .proposal(proposal)
    }

    private func documentChanges(before: Root, after: Root, revision: SBJDocumentRevision) throws -> [SBJSchemaChange] {
        func differences<T: SBJStructured>(_ old: T) throws -> [SBJStructuralDifference] {
            guard let new = after as? T else { throw SBJSchemaFailure.unsupportedOperation }
            return SBJStructuralDifferences.between(old, new, options: source.catalog.options)
        }
        guard let root = before as? any SBJStructured else { throw SBJSchemaFailure.unsupportedOperation }
        let changes = try differences(root)
        guard changes.count <= resolutionLimit else { throw SBJSchemaFailure.resourceLimit }
        var budget = SBJRuntimeEvidenceBudget(nodes: resolutionLimit, bytes: evidenceByteLimit)
        return try changes.map { difference in
            guard difference.kind != .indeterminate, let occurrence = difference.after ?? difference.before else { throw SBJSchemaFailure.unavailable }
            let snapshot = difference.after == nil ? before : after
            // Match the traversal's concrete location to its canonical declaration.
            var matches: [Occurrence] = []
            for declaration in source.catalog.declarations {
                let result = source.catalog.resolve(in: snapshot, path: declaration.path, limit: resolutionLimit) { member in
                    occurrence.identityPath.contains(member.identity) || occurrence.locationPath.contains(member.location)
                }
                guard !result.truncated else { throw SBJSchemaFailure.resourceLimit }
                matches += result.occurrences.filter { $0.locationPath == occurrence.locationPath && $0.identityPath == occurrence.identityPath && ObjectIdentifier(type(of: $0.value)) == ObjectIdentifier(type(of: occurrence.value)) }
            }
            guard matches.count == 1, let resolved = matches.first else { throw SBJSchemaFailure.invalidSelection("Cannot uniquely identify changed declaration") }
            func value(_ occurrence: SBJStructuralValueOccurrence?) throws -> SBJSchemaValue? {
                guard let occurrence else { return nil }
                guard let value = try SBJSchemaValue.readBounded(occurrence.value, options: source.catalog.options, budget: &budget) else { throw SBJSchemaFailure.unavailable }
                return value
            }
            let old = try value(difference.before)
            let new = try value(difference.after)
            return .init(address: .init(declaration: resolved.declarationPath, identityPath: resolved.identityPath, observedAt: revision, isPositional: resolved.isPositional), before: old, after: new)
        }
    }

    private func collectionReplacement(_ transformation: SBJCollectionTransformation, occurrence: Occurrence, context: Context) throws -> Any {
        let value = occurrence.value
        guard let container = SBJStructuralType.container(of: type(of: value)), let node = value as? any SBJStructuralCollectionNode else { throw SBJSchemaFailure.unsupportedOperation }
        let types = container.childTypes
        func operand(_ input: SBJSchemaValue, type: Any.Type) throws -> Any {
            guard let result = input.swiftOperand(as: type) else { throw SBJSchemaFailure.invalidArgument(index: 0, expectedType: String(reflecting: type), diagnostic: "Incompatible operand") }; return result
        }
        func element(_ input: SBJCollectionElement) throws -> Any {
            switch input {
            case .value(let v): return try operand(v, type: types[types.count - 1])
            case .declaredDefault: guard let v = node.sbjCreateCollectionElement() else { throw SBJSchemaFailure.unsupportedOperation }; return v
            }
        }
        func member(_ selector: SBJMemberSelector) throws -> Occurrence {
            let path = occurrence.declarationPath + [.member]
            let children = try resolve(path, under: occurrence, context: context)
            let selected = try children.filter { child in
                guard let member = child.members.last else { return false }
                return try matches(selector, member: member, occurrence: child, context: context)
            }
            guard selected.count == 1, let result = selected.first else { throw SBJSchemaFailure.invalidSelection("Collection operation requires exactly one member") }; return result
        }
        func location(_ selector: SBJMemberSelector) throws -> String {
            guard let location = try member(selector).members.last?.location else { throw SBJSchemaFailure.unsupportedOperation }; return location
        }
        let operation: SBJStructuralCollectionOperation
        switch transformation {
        case .append(let v): operation = .append(try element(v))
        case .insert(let v, let i): operation = .insert(try element(v), at: i)
        case .remove(let s): operation = .removeElement(atLocation: try location(s))
        case .replace(let s, let v): operation = .replaceElement(atLocation: try location(s), with: try operand(v, type: types[0]))
        case .move(let s, let i): operation = .moveElement(atLocation: try location(s), to: i)
        case .duplicate(let s): operation = .duplicateElement(atLocation: try location(s))
        case .clear: operation = .clear
        case .putKey(let k, let v): operation = .put(key: try operand(k, type: types[0]), value: try operand(v, type: types.last!))
        case .insertKey(let k, let v): operation = .insertKey(key: try operand(k, type: types[0]), value: try operand(v, type: types.last!))
        case .replaceKey(let k, let v): operation = .replaceKey(key: try operand(k, type: types[0]), value: try operand(v, type: types.last!))
        case .removeKey(let k): operation = .removeKey(try operand(k, type: types[0]))
        case .insertMember(let v): operation = .insertMember(try element(v))
        case .replaceMember(let s, let v): operation = .replaceMember(old: try member(s).value, new: try operand(v, type: types[0]))
        case .removeMember(let s): operation = .removeMember(try member(s).value)
        case .setOptional(let v): operation = .setOptional(try element(v))
        case .clearOptional: operation = .clearOptional
        }
        return try SBJStructuralCollectionMutation.applying(operation, to: value)
    }
}

private extension SBJValueTransformation {
    func applying(to value: Any) throws -> Any {
        func operand(_ input: SBJSchemaValue) throws -> Any {
            guard let result = input.swiftOperand(as: type(of: value)) else { throw SBJSchemaFailure.invalidArgument(index: 0, expectedType: String(reflecting: type(of: value)), diagnostic: "Incompatible operand") }; return result
        }
        let operation: SBJStructuralValueOperation
        switch self {
        case .assign(let v): return try operand(v)
        case .toggle: operation = .toggle
        case .increase(let v): operation = .increase(try operand(v))
        case .decrease(let v): operation = .decrease(try operand(v))
        case .multiply(let v): operation = .multiply(try operand(v))
        case .divide(let v): operation = .divide(try operand(v))
        case .appendText(let v): operation = .appendText(v)
        case .prependText(let v): operation = .prependText(v)
        case .removeText(let v): operation = .removeText(v)
        case .replaceText(let v, let replacement): operation = .replaceText(v, with: replacement)
        case .advanceDate(let v): operation = .advanceDate(v)
        }
        return try SBJStructuralValueMutation.applying(operation, to: value)
    }
}

private extension SBJRuntimeSchemaActor {
    private func stageCommand(_ invocation: SBJMethodInvocation, context: Context) throws -> SBJExecutionResult {
        guard pending == nil, pendingCommand == nil, !committing, commandLifecycle.canDispatch,
              let handler = host.commands else { throw SBJSchemaFailure.unauthorized }
        committing = true
        defer { committing = false }
        let receiver = try exact(invocation.receiver, context: context)
        let methods = source.catalog.methods(at: receiver.declarationPath).filter { $0.definition.identifier == invocation.method }
        guard methods.count == 1, let method = methods.first, method.definition.effect == .externalCommand,
              !method.definition.isMutating, ObjectIdentifier(type(of: receiver.value)) == ObjectIdentifier(method.ownerType) else { throw SBJSchemaFailure.unsupportedOperation }
        guard host.permitsCommand(method) else { throw SBJSchemaFailure.unauthorized }
        let parameters = method.definition.parameters
        guard parameters.count == invocation.arguments.count else { throw SBJSchemaFailure.invalidArgument(index: 0, expectedType: "\(parameters.count) arguments", diagnostic: "Argument count mismatch") }
        // Encode the actual validated Swift operands, not their model spellings.
        let arguments = try zip(invocation.arguments, parameters).enumerated().map { index, pair -> Data in
            guard let value = pair.0.swiftOperand(as: pair.1.valueType), let encodable = value as? any Encodable else {
                throw SBJSchemaFailure.invalidArgument(index: index, expectedType: String(reflecting: pair.1.valueType), diagnostic: "Incompatible or non-encodable command operand")
            }
            return try JSONEncoder().encode(encodable)
        }
        var json = Data("[".utf8)
        for (index, value) in arguments.enumerated() { if index > 0 { json.append(Data(",".utf8)) }; json.append(value) }
        json.append(Data("]".utf8))
        _ = try method.definition.decodeArguments(fromJSON: json)
        guard let location = receiver.locationPath else { throw SBJSchemaFailure.unsupportedOperation }
        let selection = SBJAICommandSelection(id: UUID(), documentID: context.revision.documentID, revision: context.revision.revision,
            method: method, instancePath: location, receiverIdentityPath: receiver.identityPath, receiverIsPositional: receiver.isPositional, arguments: json)
        let request = try handler.prepare(selection)
        let proposal = SBJSchemaProposal(id: request.id, basedOn: context.revision, content: .command(.init(receiver: invocation.receiver, method: invocation.method, arguments: invocation.arguments, destination: request.destination)))
        if handler.needsReview(request) {
            pendingCommand = (proposal, request)
            return .proposal(proposal)
        }
        return .receipt(try dispatchCommand(request, proposal: proposal))
    }

    func dispatchCommand(_ request: SBJAICommandRequest, proposal: SBJSchemaProposal) throws -> SBJSchemaExecutionReceipt {
        guard let handler = host.commands, host.permitsCommand(request.selection.method), commandLifecycle.canDispatch else { throw SBJSchemaFailure.unauthorized }
        let document = host.readDocument()
        let revision = document.map { SBJDocumentRevision(documentID: $0.id, revision: $0.revision) }
        guard let document, revision == proposal.basedOn else { throw SBJSchemaFailure.staleRevision(expected: proposal.basedOn, actual: revision) }
        guard case .command(let command) = proposal.content else { throw SBJSchemaFailure.unsupportedOperation }
        let receiver = try exact(command.receiver, context: .init(document: document, revision: proposal.basedOn))
        guard receiver.locationPath == request.selection.instancePath, receiver.identityPath == request.selection.receiverIdentityPath else { throw SBJSchemaFailure.unauthorized }
        try handler.revalidate(request)
        let latest = host.readDocument().map { SBJDocumentRevision(documentID: $0.id, revision: $0.revision) }
        guard latest == proposal.basedOn else { throw SBJSchemaFailure.staleRevision(expected: proposal.basedOn, actual: latest) }
        try commandLifecycle.dispatch(request, handler: handler)
        let disposition: SBJExecutionDisposition = commandLifecycle.acknowledgment(for: request.id).map { .acknowledged($0) } ?? .dispatched
        return .init(proposalID: request.id, disposition: disposition)
    }
}
