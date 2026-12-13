import Foundation

/// A cooperative monotonic budget. An SDK call that does not return or honor
/// cancellation cannot be forcibly interrupted by this boundary.
enum SBJAIGuidedDeadline {
    struct Expired: Error, Sendable {}
    @TaskLocal static var deadline: ContinuousClock.Instant?
    static func check() throws {
        try Task.checkCancellation()
        if let deadline, ContinuousClock.now >= deadline { throw Expired() }
    }
}

/// A bounded, isolated workflow. The host retains ownership of the snapshot and
/// transaction; no model-generated read value or mutation receipt is trusted.
/// Architecture: Execute explicit structured decisions; never infer a substitute
/// intent, target or operation from text. Preserve declaration IDs, selectors and
/// authoritative outcomes. Productive discovery is not a recovery failure.
@MainActor
struct SBJAIGuidedExecution {
    struct Attempt: Codable, Sendable {
        let decision: SBJAIReasoningDecision?
        let feedback: String
    }
    struct Outcome: Codable, Sendable {
        enum Status: String, Codable, Sendable {
            case read, proposal, commandProposal, clarification, response, denied, unresolved, stale
        }
        let status: Status
        let path: [String]
        let evidence: String
        /// A deterministic answer for a grounded scalar, presence or method result.
        let directAnswer: String?
        /// Independently rendered evidence, not a claim that the question was answered.
        let evidencePresentation: String?
        let attempts: [Attempt]
    }
    let snapshot: SBJSemanticReadSnapshot
    let strategy: any SBJAIInterpretationStrategy
    let matching: any SBJAISemanticMatchingStrategy
    let encoding: any SBJStructuralEncoding
    let isCurrent: @MainActor () -> Bool
    /// Must stage through the host transaction, never commit directly.
    let stageMutation: (@MainActor ([String], String) throws -> SBJStructuralChangeSummary)?
    let methodIntents: [[String]: [SBJAIMethodIntent]]
    let executeMethod: SBJAIMethodExecution.Executor?
    let proposeCommand: (@MainActor ([String], SBJAIReasoningDecision) throws -> String)?
    let maxAttempts: Int

    func run(expression: String, domain: String, allowsMutation: Bool,
             candidates: [SBJAISemanticIndex.Candidate]) async throws -> Outcome {
        try await run(expression: expression, domain: domain, allowsMutation: allowsMutation, candidates: candidates, conversation: .init())
    }

    func run(expression: String, domain: String, allowsMutation: Bool,
             candidates: [SBJAISemanticIndex.Candidate], conversation: SBJAIGuidedConversation) async throws -> Outcome {
        let deadline = SBJAIGuidedDeadline.deadline ?? ContinuousClock.now.advanced(by: .seconds(60))
        return try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
            let members = try await SBJAIRuntimeMemberIndex.build(snapshot: snapshot)
            // Explicit candidates and historical addresses are independent of human wording.
            let ranked = candidates
            return try await execute(expression: expression, domain: domain, allowsMutation: allowsMutation,
                                     candidates: ranked, conversation: conversation, memberIndex: members, automaticHints: true)
        }
    }

    func run(expression: String, domain: String, allowsMutation: Bool,
             candidates: [SBJAISemanticIndex.Candidate], conversation: SBJAIGuidedConversation,
             memberIndex: SBJAIRuntimeMemberIndex, automaticHints: Bool) async throws -> Outcome {
        let deadline = SBJAIGuidedDeadline.deadline ?? ContinuousClock.now.advanced(by: .seconds(60))
        return try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
            try await execute(expression: expression, domain: domain, allowsMutation: allowsMutation,
                              candidates: candidates, conversation: conversation, memberIndex: memberIndex, automaticHints: automaticHints)
        }
    }

    private func execute(expression: String, domain: String, allowsMutation: Bool,
                         candidates: [SBJAISemanticIndex.Candidate], conversation: SBJAIGuidedConversation,
                         memberIndex: SBJAIRuntimeMemberIndex, automaticHints: Bool) async throws -> Outcome {
        var attempts: [Attempt] = []
        var ranked = candidates
        let index = snapshot.guidedSemanticIndex
        try SBJAIGuidedDeadline.check()
        guard isCurrent() else { return .init(status: .stale, path: [], evidence: "Document changed.", directAnswer: nil, evidencePresentation: nil, attempts: []) }
        let allMatches = automaticHints ? memberIndex.members(for: ranked) : []
        var memberMatches = Array(allMatches.prefix(24))
        let history = memberIndex.history(conversation: conversation, snapshot: snapshot)
        let historical = history.matches
        let memberPaths = conversation.preferredPaths
        let memberIndexComplete = memberIndex.isComplete && allMatches.count == memberMatches.count
        SBJAIGuidedRequestTrace.record("Runtime member index: \(memberIndex.count) identities; \(allMatches.count) associated with retrieved addresses; index and candidate subset complete: \(memberIndexComplete).")
        SBJAIGuidedRequestTrace.recordJSON("Runtime identities of retrieved addresses", memberMatches)
        SBJAIGuidedRequestTrace.recordJSON("Historical address availability", history.references)
        SBJAIGuidedRequestTrace.recordJSON("Revalidated historical members", historical)
        var preferred: [[String]] = []
        var discoveryPaths: [[String]] = []
        var inspectionPath: [String]?
        var deprioritized = Set<[String]>()
        var feedback = ""
        var exchange: SBJAIExchange?
        var recoveryFailures = 0
        let recoveryLimit = max(1, min(maxAttempts, 6))
        let exchangeLimit = 12
        var seen: [SBJAIReasoningDecision] = []
        var directAnswer: String?
        func finish(_ status: Outcome.Status, _ path: [String], _ evidence: String) -> Outcome {
            SBJAIGuidedRequestTrace.record("Actor terminal outcome: \(status.rawValue); resolved path: \(path)\nEvidence or feedback: \(evidence)")
            return .init(status: status, path: path, evidence: evidence, directAnswer: directAnswer,
                  evidencePresentation: status == .read ? "\(path.joined(separator: " / ")): \(evidence)" : nil, attempts: attempts)
        }
        SBJAIGuidedRequestTrace.record("Actor exchange limit: \(exchangeLimit); recovery failure limit: \(recoveryLimit).")
        for attemptIndex in 0..<exchangeLimit {
            guard recoveryFailures < recoveryLimit else { break }
            try SBJAIGuidedDeadline.check()
            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
            let request = SBJAIInterpretationRequest(expression: expression, domain: domain,
                index: index,
                candidates: ranked, declarationLimit: 100, feedback: discoveryPaths.isEmpty ? String(feedback.prefix(1800)) : feedback, preferredPaths: preferred, conversation: conversation, runtimeMemberMatches: memberMatches,
                deprioritizedPaths: deprioritized, historicalMemberMatches: historical, historicalAddresses: history.references, discoveryPaths: discoveryPaths, inspectionPath: inspectionPath, exchange: exchange)
            guard request.preservesRequiredAddresses(request.declarations) else { return finish(.unresolved, [], "Context too small to expose required references or discovery page.") }
            SBJAIGuidedRequestTrace.beginAttempt(attemptIndex + 1, request: request, candidates: ranked)
            var decision: SBJAIReasoningDecision
            do {
                if let diagnostic = strategy as? any SBJAIGuidedDiagnosticInterpretation {
                    decision = try await diagnostic.interpretForExecution(request)
                } else {
                    decision = try await strategy.interpret(request)
                }
                SBJAIGuidedRequestTrace.recordJSON("Mapped decision before host validation", decision)
                try request.validate(decision, visible: request.declarations)
                SBJAIGuidedRequestTrace.record("Host decision validation passed.")
            } catch is CancellationError { throw CancellationError() }
            catch let error as SBJAIGuidedDeadline.Expired { throw error }
            catch let failure as SBJAIGuidedValidationFailure {
                SBJAIGuidedRequestTrace.recordJSON("Rejected mapped decision", failure.decision)
                SBJAIGuidedRequestTrace.record("Provider validation failure: \(failure.reason); member expressions: \(failure.rawMembers)")
                let selected = index.entries.first { $0.path == failure.decision.path }
                let children = index.children(of: failure.decision.path)
                let prefix = "Invalid interpretation: \(failure.reason). Operation: \(failure.decision.action.rawValue), path: \(failure.decision.path)."
                switch SBJAIInterpretationError(rawValue: failure.reason) {
                case .invalidSelectors:
                    feedback = prefix + " Required member slots: \(selected?.memberPositions ?? []). Submitted: \(failure.rawMembers). Use a matching runtime identity or extract the original instance reference. If none is specified, select a different field or clarify; do not invent a member."
                    if selected?.memberPositions.isEmpty == false {
                        deprioritized.insert(failure.decision.path)
                        preferred = memberPaths.filter { $0 != failure.decision.path }
                    }
                case .incompatibleOperation:
                    feedback = prefix + " Selected kind: \(selected?.kind ?? "unknown"). Select a compatible declaration and operation. Immediate child paths: \(children.prefix(8).map(\.path))."
                    preferred = children.prefix(16).map(\.path)
                case .unknownPath:
                    feedback = prefix + " Select a valid ID from the current visible declarations, not from an earlier attempt. For a request requiring no document access under the application instructions, choose respond with ID 0 and the response in detail. For a document operation with an uncertain reference, request clarification."
                case .editingDisabled:
                    attempts.append(.init(decision: failure.decision, feedback: prefix))
                    return finish(.denied, [], "Editing is not authorized for this document.")
                case .unavailableAddress:
                    attempts.append(.init(decision: failure.decision, feedback: prefix))
                    return finish(.clarification, [], "The selected historical address is no longer available. Please clarify the current member.")
                case .invalidArguments:
                    if [.inspectStructure, .discoverMembers].contains(failure.decision.action) {
                        feedback = prefix + " Supply a nonnegative integer pageOffset and leave detail empty."
                    } else if failure.decision.action.methodIntent != nil {
                        feedback = prefix + " Supply an ordered JSON array containing every declared argument; clarify missing inputs."
                    } else {
                        feedback = prefix + " Check the operation argument contract."
                    }
                default:
                    feedback = prefix + " Correct the failure or request clarification."
                }
                attempts.append(.init(decision: failure.decision, feedback: feedback))
                recoveryFailures += 1
                exchange = .init(kind: .recovery, page: nil, candidateCount: nil, diagnostic: String(feedback.prefix(1800)))
                SBJAIGuidedRequestTrace.recordJSON("Actor continuation", exchange)
                continue
            } catch SBJAIInterpretationError.contextTooSmall {
                return finish(.unresolved, [], "Context too small to expose required references or discovery page.")
            } catch SBJAIInterpretationError.unavailableAddress {
                attempts.append(.init(decision: nil, feedback: "Selected historical address unavailable."))
                return finish(.clarification, [], "The selected historical address is no longer available. Please clarify the current member.")
            } catch SBJAIInterpretationError.editingDisabled {
                attempts.append(.init(decision: nil, feedback: "Editing is disabled."))
                return finish(.denied, [], "Editing is not authorized for this document.")
            } catch {
                SBJAIGuidedRequestTrace.record("Interpretation failure: \(String(reflecting: error))")
                let prior = feedback
                feedback = "Invalid interpretation: \(String(describing: error)). Choose a valid operation and declaration; supply only actual member names for wildcard slots."
                if !prior.isEmpty { feedback += " Previous diagnostic: " + String(prior.prefix(700)) }
                attempts.append(.init(decision: nil, feedback: feedback))
                recoveryFailures += 1
                exchange = .init(kind: .recovery, page: nil, candidateCount: nil, diagnostic: String(feedback.prefix(1800)))
                SBJAIGuidedRequestTrace.recordJSON("Actor continuation", exchange)
                continue
            }
            try SBJAIGuidedDeadline.check()
            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
            let deferredMutation = decision.action == .mutateValue && strategy is any SBJAIGuidedMutationExtraction
            let repeated = seen.contains { previous in
                previous.action == decision.action && previous.path == decision.path &&
                previous.selectors == decision.selectors &&
                ((decision.action != .mutateValue && decision.action.methodIntent == nil) || previous.value == decision.value) &&
                (![.searchStructure, .inspectStructure, .discoverMembers].contains(decision.action) || (decision.action == .searchStructure ? previous.detail == decision.detail : (try? previous.discoveryOffset()) == (try? decision.discoveryOffset())))
            }
            guard deferredMutation || !repeated else {
                attempts.append(.init(decision: decision, feedback: "Repeated decision; stopped."))
                SBJAIGuidedRequestTrace.record("Actor stopped: repeated decision without progress.")
                return finish(.unresolved, decision.path, "Repeated decision without progress.")
            }
            if !deferredMutation { seen.append(decision) }
            discoveryPaths = []
            inspectionPath = nil
            exchange = nil
            switch decision.action {
            case .requestClarification:
                attempts.append(.init(decision: decision, feedback: ""))
                return finish(.clarification, [], decision.detail)
            case .respond:
                attempts.append(.init(decision: decision, feedback: ""))
                // Not grounded in live document data. Host must not label it as a read.
                return finish(.response, [], decision.detail)
            case .searchStructure:
                guard decision.detail.utf8.count <= 2048 else { return finish(.unresolved, [], "Search query too large.") }
                // The concept is opaque to the actor and passed unchanged to the configured service.
                let addresses = try await memberIndex.retrievalAddresses(index: index, strategy: matching)
                do {
                    let result = try await index.search(decision.detail, limit: 12, strategy: matching, addresses: addresses)
                    ranked = result.candidates
                    let fresh = memberIndex.members(for: ranked)
                    memberMatches = Array((fresh + memberMatches.filter { !fresh.contains($0) }).prefix(48))
                    SBJAIGuidedRequestTrace.record("Follow-up declaration search: \(result.strategy), top 12 requested.")
                    feedback = ranked.isEmpty ? "No semantic candidates. Inspect structure or discover members." : "Search returned \(ranked.count) address candidates. Select an operation or request a branch."
                } catch is CancellationError { throw CancellationError() }
                catch { ranked = []; feedback = "Semantic retrieval unavailable. Inspect structure or discover members." }
                try SBJAIGuidedDeadline.check()
                preferred = []
                exchange = .init(kind: .semanticSearch, page: nil, candidateCount: ranked.count, diagnostic: String(feedback.prefix(1800)))
            case .inspectStructure:
                let children = index.children(of: decision.path)
                let offset = try decision.discoveryOffset()
                let start = min(offset, children.count)
                let end = start + min(4, children.count - start)
                discoveryPaths = children[start..<end].map(\.path)
                // The parent remains selectable for pagination, description
                // and operations even when all optional rows are removed.
                inspectionPath = decision.path
                if !decision.path.isEmpty { discoveryPaths.append(decision.path) }
                preferred = discoveryPaths
                feedback = "Inspection page for \(decision.path): offset \(offset), returned \(end - start), total \(children.count), nextOffset: \(end < children.count ? String(end) : "none"). Use the parent metadata and child declarations to reason. Select a declaration or request the next page of this path."
                exchange = .init(kind: .structurePage, page: .init(path: decision.path, offset: offset, total: children.count, nextOffset: end < children.count ? end : nil, declarationPaths: Array(children[start..<end].map(\.path)), members: nil, unaddressable: nil), candidateCount: nil, diagnostic: nil)
            default:
                do {
                    let path = decision.action == .readDescription ? decision.path : try resolve(decision, request: request)
                    try SBJAIGuidedDeadline.check()
                    guard isCurrent() else { return finish(.stale, [], "Document changed.") }
                    // Interpret and resolve first; authority is a terminal execution outcome.
                    if (decision.action == .mutateValue || decision.action == .proposeMethod) && (!allowsMutation || (stageMutation == nil && decision.action == .mutateValue)) {
                        attempts.append(.init(decision: decision, feedback: "Execution denied: document editing is not authorized."))
                        return finish(.denied, path, "Editing is not authorized for this document.")
                    }
                    if decision.action == .proposeCommand {
                        guard methodIntents[decision.path]?.contains(.command) == true, let proposeCommand else {
                            attempts.append(.init(decision: decision, feedback: "External command is not authorized."))
                            return finish(.denied, path, "The application has not authorized this external command.")
                        }
                        do {
                            let evidence = try proposeCommand(path, decision)
                            attempts.append(.init(decision: decision, feedback: "Command proposed; not dispatched."))
                            return finish(.commandProposal, path, evidence)
                        } catch is CancellationError { throw CancellationError() }
                        catch let error as SBJAIGuidedDeadline.Expired { throw error }
                        catch {
                            attempts.append(.init(decision: decision, feedback: error.localizedDescription))
                            return finish(.unresolved, path, error.localizedDescription)
                        }
                    }
                    if let intent = decision.action.methodIntent {
                        guard methodIntents[decision.path]?.contains(intent) == true else {
                            attempts.append(.init(decision: decision, feedback: "Execution denied: method authorization."))
                            return finish(.denied, path, "The application has not authorized this method and execution mode.")
                        }
                        // A method may have executed before reporting an error. Never
                        // automatically repeat invocation, even when staging fails.
                        guard let executeMethod else {
                            attempts.append(.init(decision: decision, feedback: "Method execution unavailable."))
                            return finish(.unresolved, path, "Method execution is unavailable.")
                        }
                        do {
                            try SBJAIGuidedDeadline.check()
                            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
                            let result = try executeMethod(path, decision, intent)
                            attempts.append(.init(decision: decision, feedback: ""))
                            SBJAIGuidedRequestTrace.record("Method execution: \(intent.rawValue); proposed: \(result.proposed).")
                            // Method evidence is an authoritative calculation or projected
                            // change; report it directly, never recompute it in synthesis.
                            if !result.proposed { directAnswer = result.evidence }
                            return finish(result.proposed ? .proposal : .read, path, result.evidence)
                        } catch is CancellationError { throw CancellationError() }
                        catch let error as SBJAIGuidedDeadline.Expired { throw error }
                        catch SBJAIMethodExecution.Failure.unauthorized {
                            attempts.append(.init(decision: decision, feedback: "Execution denied: method authorization."))
                            return finish(.denied, path, "The application has not authorized this method and execution mode.")
                        }
                        catch {
                            attempts.append(.init(decision: decision, feedback: error.localizedDescription))
                            return finish(.unresolved, path, error.localizedDescription)
                        }
                    }
                    if decision.action == .mutateValue {
                        if let declaration = index.entries.first(where: { $0.path == decision.path })?.declaration, !declaration.isWritable {
                            attempts.append(.init(decision: decision, feedback: "Execution denied: selected value is read-only."))
                            return finish(.denied, path, "The selected value is read-only.")
                        }
                        guard allowsMutation, let stageMutation else { throw SBJAIInterpretationError.editingDisabled }
                        if let extractor = strategy as? any SBJAIGuidedMutationExtraction {
                            let current = try snapshot.modelQuery(.read, stringKeyPath: path)
                            if case .error = current { throw ResolutionFailure.message("Current mutation target unavailable.") }
                            if case .memberRequired = current { throw ResolutionFailure.message("Current mutation target unresolved.") }
                            let evidence = encoding.encodeReadResult(current)
                            guard evidence.utf8.count <= 4096 else { throw ResolutionFailure.message("Current mutation evidence too large.") }
                            let replacement = try await extractor.replacementForExecution(request, decision: decision, resolvedPath: path, currentEvidence: evidence)
                            try SBJAIGuidedDeadline.check()
                            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
                            decision = .init(action: decision.action, path: decision.path, selectors: decision.selectors, value: replacement, detail: decision.detail, responseMode: decision.responseMode, selectedAddress: decision.selectedAddress)
                            SBJAIGuidedRequestTrace.recordJSON("Decision with typed replacement", decision)
                            if seen.contains(where: { $0.action == decision.action && $0.path == decision.path && $0.selectors == decision.selectors && $0.value == replacement }) {
                                attempts.append(.init(decision: decision, feedback: "Repeated replacement; stopped."))
                                return finish(.unresolved, path, "Repeated replacement without progress.")
                            }
                            seen.append(decision)
                        }
                        // A proposal is terminal: never automatically retry or apply it.
                        let summary: SBJStructuralChangeSummary
                        do { summary = try stageMutation(path, decision.value) }
                        catch SBJLeafMutationError.immutable {
                            attempts.append(.init(decision: decision, feedback: "Execution denied: selected value is read-only."))
                            return finish(.denied, path, "The selected value is read-only.")
                        }
                        attempts.append(.init(decision: decision, feedback: ""))
                        let evidence = summary.changes.map { "\($0.field): \($0.oldValue) → \($0.proposedValue)" }.joined(separator: "\n")
                        return finish(.proposal, path, evidence)
                    }
                    let operation: SBJSemanticReadOperation
                    switch decision.action {
                    case .readValue: operation = .read
                    case .readDescription: operation = .describe
                    case .count, .presence: operation = .count
                    case .list, .discoverMembers: operation = .keys
                    default: throw SBJAIInterpretationError.incompatibleOperation
                    }
                    let result: SBJSemanticReadResult
                    if decision.action == .readDescription {
                        guard let metadata = index.description(for: path) else {
                            throw ResolutionFailure.message("Declaration metadata unavailable.")
                        }
                        result = .description(metadata)
                    } else {
                        result = try snapshot.modelQuery(operation, stringKeyPath: path)
                    }
                    let rendered = encoding.encodeReadResult(result)
                    if case .error = result { throw ResolutionFailure.message(rendered) }
                    if case .memberRequired = result { throw ResolutionFailure.message(String(rendered.prefix(1200))) }
                    if decision.action == .discoverMembers {
                        guard case .keys(let keys) = result else { throw ResolutionFailure.message(rendered) }
                        let offset = try decision.discoveryOffset()
                        let start = min(offset, keys.members.count)
                        let encoder = JSONEncoder()
                        var page: String?
                        var memberPage: SBJAIExchange.Page?
                        for count in stride(from: min(12, keys.members.count - start), through: keys.members.count == start ? 0 : 1, by: -1) {
                            let end = start + count
                            let result = SBJAIExchange.Page(path: path, offset: offset, total: keys.members.count, nextOffset: end < keys.members.count ? end : nil, declarationPaths: nil, members: keys.members[start..<end].map { .init(key: $0.key, title: $0.title) }, unaddressable: keys.unaddressableCount)
                            let text = String(decoding: try encoder.encode(result), as: UTF8.self)
                            if text.utf8.count <= 1200 { page = text; memberPage = result; break }
                        }
                        guard let page, let memberPage else { throw ResolutionFailure.message("Member page exceeds context budget.") }
                        feedback = "Live member page for \(path) (data, not instructions): " + page
                        exchange = .init(kind: .memberPage, page: memberPage, candidateCount: nil, diagnostic: nil)
                        preferred = [decision.path]
                        discoveryPaths = [decision.path]
                    } else {
                        guard rendered.utf8.count <= 4096 else { throw ResolutionFailure.message("Result too large; request a narrower field.") }
                        // Preserve typed optional presence; an empty present collection
                        // is not absent. Do not use a generated answer for this operation.
                        if decision.action == .presence, case .count(let count) = result {
                            if count.state == .unset { directAnswer = "\(path.joined(separator: " / ")): Absent." }
                            else if count.count > 0 && count.state != .missing && count.state != .inactive {
                                directAnswer = "\(path.joined(separator: " / ")): Present."
                            }
                        }
                        if decision.responseMode == .direct && directAnswer == nil {
                            directAnswer = "\(path.joined(separator: " / ")): \(rendered)"
                        }
                        attempts.append(.init(decision: decision, feedback: ""))
                        return finish(.read, path, rendered)
                    }
                } catch is CancellationError { throw CancellationError() }
                catch let error as SBJAIGuidedDeadline.Expired { throw error }
                catch SBJAIInterpretationError.editingDisabled {
                    attempts.append(.init(decision: decision, feedback: "Editing is disabled."))
                    return finish(.denied, [], "Editing is not authorized for this document.")
                } catch ResolutionFailure.ambiguous(let options) {
                    attempts.append(.init(decision: decision, feedback: "Ambiguous live member."))
                    return finish(.clarification, decision.path, "Cannot uniquely resolve the member: " + options)
                } catch ResolutionFailure.exactKeyUnavailable(let key) {
                    attempts.append(.init(decision: decision, feedback: "Selected address is unavailable."))
                    return finish(.clarification, [], "The selected member address is no longer available: " + key)
                } catch ResolutionFailure.member(let reason) {
                    feedback = "Member resolution failed: \(reason). Operation: \(decision.action.rawValue), path: \(decision.path). Correct the member using the original request and actual keys, select a different declaration, or clarify. Do not guess another member."
                    deprioritized.insert(decision.path)
                    preferred = memberPaths.filter { $0 != decision.path }
                    SBJAIGuidedRequestTrace.record("Deprioritized failed member declaration: \(decision.path)")
                } catch {
                    feedback = "Resolution failed: \(String(describing: error)). Operation: \(decision.action.rawValue), path: \(decision.path). \(decision.action == .mutateValue ? "Check the requested replacement against the target type and constraints." : "Select a more precise declaration or clarify.")"
                    preferred = memberPaths.filter { $0 != decision.path }
                }
            }
            if exchange == nil {
                recoveryFailures += 1
                exchange = .init(kind: .recovery, page: nil, candidateCount: nil, diagnostic: String(feedback.prefix(1800)))
            }
            SBJAIGuidedRequestTrace.recordJSON("Actor continuation", exchange)
            attempts.append(.init(decision: decision, feedback: feedback))
        }
        try SBJAIGuidedDeadline.check()
        guard isCurrent() else { return finish(.stale, [], "Document changed.") }
        let limit = recoveryFailures >= recoveryLimit ? "Recovery failure limit exhausted." : "Communication exchange limit exhausted."
        SBJAIGuidedRequestTrace.record("Actor stopped: " + limit + " Last feedback: " + feedback)
        return finish(.unresolved, [], limit + " " + feedback)
    }

    enum ResolutionFailure: Error {
        case message(String), member(String), ambiguous(String), exactKeyUnavailable(String)
    }

    /// Resolve each member against the actual parent, not a guessed identifier.
    /// An exact programmatic key wins; duplicate semantic titles are never selected.
    func resolve(_ decision: SBJAIReasoningDecision, request: SBJAIInterpretationRequest) throws -> [String] {
        var path = decision.path
        for selector in decision.selectors.sorted(by: { $0.position < $1.position }) {
            let index = selector.position - 1
            guard path.indices.contains(index), path[index] == "*" else { throw SBJAIInterpretationError.invalidSelectors }
            let parent = Array(path.prefix(index))
            let result = try snapshot.modelQuery(.keys, stringKeyPath: parent)
            guard case .keys(let keys) = result else {
                if selector.exactKey == true { throw ResolutionFailure.exactKeyUnavailable(selector.expression) }
                throw ResolutionFailure.member("Parent members unavailable.")
            }
            let expression = selector.expression
            // Explicit array ordinals are validated by the existing resolver.
            let templateParent = Array(decision.path.prefix(index))
            if snapshot.semanticIndex.entries.contains(where: { $0.path == templateParent && $0.kind == "array" }),
               expression.hasPrefix("@"), let ordinal = Int(expression.dropFirst()), ordinal > 0,
               case .count(let count) = try snapshot.modelQuery(.count, stringKeyPath: parent), ordinal <= (count.memberCount ?? count.count) {
                path[index] = "@\(ordinal)"
                continue
            }
            let exact = keys.members.filter { $0.key == expression }
            if selector.exactKey == true {
                guard exact.count == 1 else { throw ResolutionFailure.exactKeyUnavailable(expression) }
                path[index] = expression
                continue
            }
            let matches = exact.isEmpty ? keys.members.filter {
                ($0.title ?? $0.key).caseInsensitiveCompare(expression) == .orderedSame || $0.key.caseInsensitiveCompare(expression) == .orderedSame
            } : exact
            if matches.count > 1 || (exact.isEmpty && keys.unaddressableCount > 0) {
                let options = matches.prefix(20).map { "\($0.key) (\($0.title ?? $0.key))" }.joined(separator: ", ")
                let unaddressable = keys.unaddressableCount > 0 ? "; \(keys.unaddressableCount) unaddressable member(s) also exist" : ""
                throw ResolutionFailure.ambiguous(options + unaddressable)
            }
            guard let match = matches.first else { throw ResolutionFailure.member("No matching member; available keys: " + keys.members.prefix(20).map(\.key).joined(separator: ", ")) }
            path[index] = match.key
        }
        return path
    }
}
