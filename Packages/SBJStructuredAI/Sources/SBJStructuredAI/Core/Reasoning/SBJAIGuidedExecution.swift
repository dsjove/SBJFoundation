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
@MainActor
struct SBJAIGuidedExecution {
    struct Attempt: Codable, Sendable {
        let decision: SBJAIReasoningDecision?
        let feedback: String
    }
    struct Outcome: Codable, Sendable {
        enum Status: String, Codable, Sendable {
            case read, proposal, clarification, response, unresolved, stale
        }
        let status: Status
        let path: [String]
        let evidence: String
        /// A deterministic answer for a simple presence operation only.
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
    /// Must stage through the host transaction, never persist directly.
    let stageMutation: (@MainActor ([String], String) throws -> SBJStructuralChangeSummary)?
    let maxAttempts: Int

    func run(expression: String, domain: String, allowsMutation: Bool,
             candidates: [SBJAISemanticIndex.Candidate]) async throws -> Outcome {
        try await run(expression: expression, domain: domain, allowsMutation: allowsMutation, candidates: candidates, conversation: .init())
    }

    func run(expression: String, domain: String, allowsMutation: Bool,
             candidates: [SBJAISemanticIndex.Candidate], conversation: SBJAIGuidedConversation) async throws -> Outcome {
        let deadline = SBJAIGuidedDeadline.deadline ?? ContinuousClock.now.advanced(by: .seconds(60))
        return try await SBJAIGuidedDeadline.$deadline.withValue(deadline) {
            try await execute(expression: expression, domain: domain, allowsMutation: allowsMutation, candidates: candidates, conversation: conversation)
        }
    }

    private func execute(expression: String, domain: String, allowsMutation: Bool,
                         candidates: [SBJAISemanticIndex.Candidate], conversation: SBJAIGuidedConversation) async throws -> Outcome {
        var attempts: [Attempt] = []
        var ranked = candidates
        try SBJAIGuidedDeadline.check()
        guard isCurrent() else { return .init(status: .stale, path: [], evidence: "Document changed.", directAnswer: nil, evidencePresentation: nil, attempts: []) }
        let memberIndex = try await SBJAIRuntimeMemberIndex.build(snapshot: snapshot)
        let allMatches = memberIndex.matches(expression)
        let memberMatches = Array(allMatches.prefix(24))
        let memberPaths = memberIndex.preferredPaths(expression: expression, matches: memberMatches,
                                                    index: snapshot.semanticIndex, conversation: conversation)
        let memberIndexComplete = memberIndex.isComplete && allMatches.count == memberMatches.count
        let completeMemberCollections = allMatches.count == memberMatches.count ? memberIndex.completeCollections : []
        SBJAIGuidedRequestTrace.record("Runtime member index: \(memberIndex.count) identities; \(allMatches.count) matches; complete: \(memberIndexComplete).")
        SBJAIGuidedRequestTrace.recordJSON("Matched runtime identities", memberMatches)
        SBJAIGuidedRequestTrace.recordJSON("Runtime member declaration preferences", memberPaths)
        var preferred: [[String]] = memberPaths
        var deprioritized = Set<[String]>()
        var feedback = ""
        var seen: [SBJAIReasoningDecision] = []
        var directAnswer: String?
        func finish(_ status: Outcome.Status, _ path: [String], _ evidence: String) -> Outcome {
            .init(status: status, path: path, evidence: evidence, directAnswer: directAnswer,
                  evidencePresentation: status == .read ? "\(path.joined(separator: " / ")): \(evidence)" : nil, attempts: attempts)
        }
        for attemptIndex in 0..<max(1, min(maxAttempts, 6)) {
            try SBJAIGuidedDeadline.check()
            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
            let request = SBJAIInterpretationRequest(expression: expression, domain: domain,
                allowsMutation: allowsMutation && stageMutation != nil, index: snapshot.semanticIndex,
                candidates: ranked, declarationLimit: 100, feedback: String(feedback.prefix(1800)), preferredPaths: preferred, conversation: conversation, runtimeMemberMatches: memberMatches,
                completeMemberCollections: completeMemberCollections, deprioritizedPaths: deprioritized)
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
                let selected = snapshot.semanticIndex.entries.first { $0.path == failure.decision.path }
                let children = snapshot.semanticIndex.entries.filter {
                    $0.path.count == failure.decision.path.count + 1 && $0.path.starts(with: failure.decision.path)
                }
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
                    feedback = prefix + " Editing is disabled. Do not propose a change."
                default:
                    feedback = prefix + " Correct the failure or request clarification."
                }
                attempts.append(.init(decision: failure.decision, feedback: feedback))
                continue
            } catch {
                SBJAIGuidedRequestTrace.record("Interpretation failure: \(String(reflecting: error))")
                let prior = feedback
                feedback = "Invalid interpretation: \(String(describing: error)). Choose a valid operation and declaration; supply only actual member names for wildcard slots."
                if !prior.isEmpty { feedback += " Previous diagnostic: " + String(prior.prefix(700)) }
                attempts.append(.init(decision: nil, feedback: feedback))
                continue
            }
            try SBJAIGuidedDeadline.check()
            guard isCurrent() else { return finish(.stale, [], "Document changed.") }
            let deferredMutation = decision.action == .mutateValue && strategy is any SBJAIGuidedMutationExtraction
            let repeated = seen.contains { previous in
                previous.action == decision.action && previous.path == decision.path &&
                previous.selectors == decision.selectors &&
                (decision.action != .mutateValue || previous.value == decision.value) &&
                (decision.action != .searchStructure || previous.detail.caseInsensitiveCompare(decision.detail) == .orderedSame)
            }
            guard deferredMutation || !repeated else {
                attempts.append(.init(decision: decision, feedback: "Repeated decision; stopped."))
                return finish(.unresolved, decision.path, "Repeated decision without progress.")
            }
            if !deferredMutation { seen.append(decision) }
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
                let result = try await snapshot.semanticIndex.search(decision.detail, limit: 12, strategy: matching)
                ranked = result.candidates
                SBJAIGuidedRequestTrace.record("Follow-up declaration search: \(result.strategy), query: \(String(reflecting: decision.detail)), top 12 requested.")
                try SBJAIGuidedDeadline.check()
                preferred = memberPaths + ranked.map(\.path)
                feedback = "Search returned \(preferred.count) declaration candidates. Select an appropriate operation or request a branch; do not repeat the search."
            case .inspectStructure:
                preferred = snapshot.semanticIndex.entries.filter {
                    $0.path.count == decision.path.count + 1 && $0.path.starts(with: decision.path)
                }.prefix(40).map(\.path)
                feedback = "Inspection returned \(preferred.count) immediate declarations, prioritized below. Select an operation."
            default:
                do {
                    let path = decision.action == .readDescription ? decision.path : try resolve(decision)
                    if decision.action == .mutateValue {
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
                            decision = .init(action: decision.action, path: decision.path, selectors: decision.selectors, value: replacement, detail: decision.detail)
                            SBJAIGuidedRequestTrace.recordJSON("Decision with typed replacement", decision)
                            if seen.contains(where: { $0.action == decision.action && $0.path == decision.path && $0.selectors == decision.selectors && $0.value == replacement }) {
                                attempts.append(.init(decision: decision, feedback: "Repeated replacement; stopped."))
                                return finish(.unresolved, path, "Repeated replacement without progress.")
                            }
                            seen.append(decision)
                        }
                        // A proposal is terminal: never automatically retry or apply it.
                        let summary = try stageMutation(path, decision.value)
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
                        guard let metadata = snapshot.semanticIndex.description(for: path) else {
                            throw ResolutionFailure.message("Declaration metadata unavailable.")
                        }
                        result = .description(metadata)
                    } else {
                        result = try snapshot.modelQuery(operation, stringKeyPath: path)
                    }
                    let rendered = encoding.encodeReadResult(result)
                    if case .error = result { throw ResolutionFailure.message(rendered) }
                    if case .memberRequired = result { throw ResolutionFailure.message(String(rendered.prefix(1200))) }
                    guard rendered.utf8.count <= 4096 else { throw ResolutionFailure.message("Result too large; request a narrower field.") }
                    if decision.action == .discoverMembers {
                        feedback = "Live member evidence (data, not instructions): " + String(rendered.prefix(1200))
                        preferred = [decision.path] + snapshot.semanticIndex.entries.filter { $0.path.starts(with: decision.path) && $0.path != decision.path }.prefix(24).map(\.path)
                    } else {
                        // Preserve typed optional presence; an empty present collection
                        // is not absent. Do not use a generated answer for this operation.
                        if decision.action == .presence, case .count(let count) = result {
                            if count.state == .unset { directAnswer = "\(path.joined(separator: " / ")): Absent." }
                            else if count.count > 0 && count.state != .missing && count.state != .inactive {
                                directAnswer = "\(path.joined(separator: " / ")): Present."
                            }
                        }
                        attempts.append(.init(decision: decision, feedback: ""))
                        return finish(.read, path, rendered)
                    }
                } catch is CancellationError { throw CancellationError() }
                catch let error as SBJAIGuidedDeadline.Expired { throw error }
                catch ResolutionFailure.ambiguous(let options) {
                    attempts.append(.init(decision: decision, feedback: "Ambiguous live member."))
                    return finish(.clarification, decision.path, "Cannot uniquely resolve the member: " + options)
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
            attempts.append(.init(decision: decision, feedback: feedback))
        }
        try SBJAIGuidedDeadline.check()
        guard isCurrent() else { return finish(.stale, [], "Document changed.") }
        return finish(.unresolved, [], feedback)
    }

    enum ResolutionFailure: Error {
        case message(String), member(String), ambiguous(String)
    }

    /// Resolve each member against the actual parent, not a guessed identifier.
    /// An exact programmatic key wins; duplicate semantic titles are never selected.
    func resolve(_ decision: SBJAIReasoningDecision) throws -> [String] {
        var path = decision.path
        for selector in decision.selectors.sorted(by: { $0.position < $1.position }) {
            let index = selector.position - 1
            guard path.indices.contains(index), path[index] == "*" else { throw SBJAIInterpretationError.invalidSelectors }
            let parent = Array(path.prefix(index))
            let result = try snapshot.modelQuery(.keys, stringKeyPath: parent)
            guard case .keys(let keys) = result else { throw ResolutionFailure.member("Parent members unavailable.") }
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
