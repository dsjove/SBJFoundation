#if canImport(FoundationModels) && !os(watchOS) && !os(tvOS) && !arch(x86_64)
import Foundation
import FoundationModels

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private enum SBJAppleReasoningAction: String {
    case readValue, readDescription, count, presence, list, mutateValue
    case searchStructure, inspectStructure, discoverMembers, requestClarification, respond
    case invokeMethod, previewMethod, proposeMethod, proposeCommand
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private enum SBJAppleResponseMode: String { case direct, compose }

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleReasoningDecision {
    @Guide(description: "Choose the action for the current intent first. readValue reads; mutateValue requests a candidate change for human confirmation. Use discovery, metadata, collection, method, clarification or response actions according to the operation contract.")
    let action: SBJAppleReasoningAction
    @Guide(description: "Numeric ID of the selected visible declaration; 0 for respond, searchStructure, requestClarification or root inspectStructure")
    let declarationID: Int
    @Guide(description: "For mutateValue, proposed scalar replacement as text. For method actions, ordered JSON argument array. All other actions require an empty string; a read never takes a replacement.")
    let value: String
    @Guide(description: "For respond, the actual answer; for requestClarification, the question; for inspectStructure or discoverMembers, empty; otherwise a short purpose or search concept. Do not copy declarations")
    let detail: String
    @Guide(description: "Zero-based page offset for inspectStructure or discoverMembers; 0 initially or returned nextOffset. Omit for other actions.")
    let pageOffset: Int?
    @Guide(description: "direct for the actual actor result; compose for explanation or reasoning over returned evidence. Neither applies a proposed change.")
    let responseMode: SBJAppleResponseMode
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private enum SBJAppleMemberReferenceKind: String { case exactKey, semanticName }

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleMemberExpression {
    @Guide(description: "One member name or exact key identified by the current request and conversation, or @n for an explicit array ordinal; empty if unspecified. Never return a wildcard or field name.")
    let expression: String
    @Guide(description: "Use exactKey for a selected known address key or explicit ordinal; semanticName for a name requiring structural resolution")
    let kind: SBJAppleMemberReferenceKind
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleIntegerReplacement { @Guide(description: "Proposed replacement of the requested type, or nil if indeterminate; not an applied value.") let value: Int? }
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleRealReplacement { @Guide(description: "Proposed replacement of the requested type, or nil if indeterminate; not an applied value.") let value: Double? }
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleBooleanReplacement { @Guide(description: "Proposed replacement of the requested type, or nil if indeterminate; not an applied value.") let value: Bool? }
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@Generable
private struct SBJAppleTextReplacement { @Guide(description: "Proposed replacement of the requested type, or nil if indeterminate; not an applied value.") let value: String? }

/// An isolated, tool-free guided generation session. Does not alter assistant state.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleGuidedInterpretation: SBJAIGuidedReasoning {
    fileprivate let model: any LanguageModel
    init(model: any LanguageModel) { self.model = model }

    func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
        let observation = try await observe(request)
        if let error = observation.validationError { throw SBJAIInterpretationError(rawValue: error) ?? .incompatibleOperation }
        try request.validate(observation.decision, visible: request.declarations.filter { observation.visiblePaths.contains($0.address) })
        return observation.decision
    }

    /// A separate tool-free synthesis pass over actual executor evidence.
    /// No current values from the interpretation decision are used.
    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String]) async throws -> String {
        try await synthesize(expression: expression, domain: domain, evidence: evidence, purpose: purpose, path: path, conversation: .init())
    }

    func synthesize(expression: String, domain: String, evidence: String, purpose: String, path: [String], conversation: SBJAIGuidedConversation) async throws -> String {
        try SBJAIGuidedDeadline.check()
        let references = conversation.synthesisContext.promptData
        let instructions = domain + "\n" + SBJAIWorkflowInstructions.synthesis
        let encoder = JSONEncoder()
        var fields = ["question": expression, "evidence": evidence, "resolved field": path.joined(separator: " / ")]
        if !references.isEmpty { fields["conversation references"] = references }
        let input = try encoder.encode(fields)
        let prompt = String(decoding: input, as: UTF8.self)
        let capacity = try await model.contextCapacity()
        let instructionTokens = capacity == nil ? nil : try await model.tokenCount(for: Instructions { instructions })
        let promptTokens = instructionTokens == nil ? nil : try await model.tokenCount(for: prompt)
        if let capacity, let instructionTokens, let promptTokens,
           !SBJAppleGuidedBudget(capacity: capacity, responseLimit: 384, structured: false).fits(instructions: instructionTokens, prompt: promptTokens) {
            SBJAIGuidedRequestTrace.record("Synthesis preflight rejected: estimated input \(instructionTokens + promptTokens) tokens exceeds reserved budget \(SBJAppleGuidedBudget(capacity: capacity, responseLimit: 384, structured: false).inputLimit).")
            throw SBJAIInterpretationError.contextTooSmall
        }
        try SBJAIGuidedDeadline.check()
        let session = LanguageModelSession(model: model, tools: [], instructions: instructions)
        let answer = try await SBJAIGuidedRequestTrace.generate("guided.synthesis", instructions: instructions, prompt: prompt, capacity: capacity, promptTokens: promptTokens, instructionTokens: instructionTokens) {
            try await session.respond(to: prompt, options: generationOptions(limit: 384)).content
        }
        SBJAIGuidedRequestTrace.record("guided.synthesis decoded answer:\n" + answer)
        try SBJAIGuidedDeadline.check()
        return answer
    }

    struct Observation: Sendable, Codable {
        let declarationID: Int
        let rawMembers: [String]
        let decision: SBJAIReasoningDecision
        let visiblePaths: [[String]]
        let promptTokens: Int?
        let instructionTokens: Int?
        let validationError: String?
    }

    private func generationOptions(limit: Int) -> GenerationOptions {
        SBJAIGuidedRequestTrace.record("Provider generation response-token limit: \(limit).")
        var options = GenerationOptions()
        options.maximumResponseTokens = limit
        return options
    }

    private struct MemberInput: Encodable {
        let question: String
        let path: [String]
        let parent: [String]
        let previousMembers: [String]
        let parentKind: String?
        let feedback: String
        let conversation: String?
        let historicalAddresses: [SBJAIInterpretationRequest.HistoricalAddress]
    }

    private func checkBudget(_ instructions: String, prompt: String, capacity: Int?, responseLimit: Int) async throws {
        try SBJAIGuidedDeadline.check()
        if let capacity, let a = try await model.tokenCount(for: Instructions { instructions }),
           let b = try await model.tokenCount(for: prompt), !SBJAppleGuidedBudget(capacity: capacity, responseLimit: responseLimit, structured: true).fits(instructions: a, prompt: b) {
            SBJAIGuidedRequestTrace.record("Specialized generation preflight rejected: estimated input \(a + b) tokens exceeds reserved budget \(SBJAppleGuidedBudget(capacity: capacity, responseLimit: responseLimit, structured: true).inputLimit).")
            throw SBJAIInterpretationError.contextTooSmall
        }
    }

    fileprivate func replacement(request: SBJAIInterpretationRequest, target: SBJAIInterpretationRequest.Declaration,
                             members: [String], currentEvidence: String?, resolvedPath: [String]?, capacity: Int?) async throws -> String {
        let instructions = request.domain + "\n" + SBJAIWorkflowInstructions.replacement
        var fields = ["question": request.expression, "path": target.path.joined(separator: " / "), "type": target.scalarType, "constraints": target.constraints, "members": members.joined(separator: " / "), "feedback": String(request.feedback.prefix(500)), "current evidence": currentEvidence ?? "Not available", "resolved path": resolvedPath?.joined(separator: " / ") ?? "Not resolved"]
        if !request.conversation.promptData.isEmpty { fields["conversation"] = request.conversation.promptData }
        let input = try JSONEncoder().encode(fields)
        let prompt = String(decoding: input, as: UTF8.self)
        try await checkBudget(instructions, prompt: prompt, capacity: capacity, responseLimit: 128)
        try SBJAIGuidedDeadline.check()
        let session = LanguageModelSession(model: model, tools: [], instructions: instructions)
        let options = generationOptions(limit: 128)
        switch target.scalarType {
        case "Int", "Int8", "Int16", "Int32", "Int64", "UInt8", "UInt16", "UInt32":
            guard let value = try await SBJAIGuidedRequestTrace.generate("guided.replacement", instructions: instructions, prompt: prompt, capacity: capacity, promptTokens: nil, instructionTokens: nil, operation: { try await session.respond(to: prompt, generating: SBJAppleIntegerReplacement.self, options: options).content.value }) else { throw SBJAIInterpretationError.missingDetail }
            SBJAIGuidedRequestTrace.record("Raw decoded replacement: \(String(reflecting: value))")
            return String(value)
        case "Double", "Float":
            guard let value = try await SBJAIGuidedRequestTrace.generate("guided.replacement", instructions: instructions, prompt: prompt, capacity: capacity, promptTokens: nil, instructionTokens: nil, operation: { try await session.respond(to: prompt, generating: SBJAppleRealReplacement.self, options: options).content.value }), value.isFinite else { throw SBJAIInterpretationError.missingDetail }
            SBJAIGuidedRequestTrace.record("Raw decoded replacement: \(String(reflecting: value))")
            return String(value)
        case "Bool":
            guard let value = try await SBJAIGuidedRequestTrace.generate("guided.replacement", instructions: instructions, prompt: prompt, capacity: capacity, promptTokens: nil, instructionTokens: nil, operation: { try await session.respond(to: prompt, generating: SBJAppleBooleanReplacement.self, options: options).content.value }) else { throw SBJAIInterpretationError.missingDetail }
            SBJAIGuidedRequestTrace.record("Raw decoded replacement: \(String(reflecting: value))")
            return String(value)
        default:
            guard let value = try await SBJAIGuidedRequestTrace.generate("guided.replacement", instructions: instructions, prompt: prompt, capacity: capacity, promptTokens: nil, instructionTokens: nil, operation: { try await session.respond(to: prompt, generating: SBJAppleTextReplacement.self, options: options).content.value }) else { throw SBJAIInterpretationError.missingDetail }
            SBJAIGuidedRequestTrace.record("Raw decoded replacement: \(String(reflecting: value))")
            return value
        }
    }

    func observe(_ request: SBJAIInterpretationRequest) async throws -> Observation {
        try SBJAIGuidedDeadline.check()
        try await model.prepareAssistantModel()
        var visible = request.declarations
        let capacity = try await model.contextCapacity()
        let instructionTokens = try await model.tokenCount(for: Instructions { request.instructions })
        var compact = false
        var prompt = try request.prompt(declarations: visible, compact: compact)
        var measuredPromptTokens: Int?
        if let capacity, let instructionTokens {
            let budget = SBJAppleGuidedBudget(capacity: capacity, responseLimit: 384, structured: true)
            SBJAIGuidedRequestTrace.record("Interpretation preflight input-token budget: \(budget.inputLimit) of reported capacity \(capacity); reserved \(budget.reserve) including requested output (384); hidden overhead not measured.")
            // Reserve half for guided schema, generation and provider overhead.
            // Actual schema cost is not reported by this preflight.
            while true {
                try SBJAIGuidedDeadline.check()
                guard let tokens = try await model.tokenCount(for: prompt) else { break }
                SBJAIGuidedRequestTrace.record("Projection trial: \(visible.count) rows; compact=\(compact); prompt=\(tokens) tokens; instructions=\(instructionTokens) tokens; input limit=\(budget.inputLimit).")
                if budget.fits(instructions: instructionTokens, prompt: tokens) { measuredPromptTokens = tokens; break }
                guard !visible.isEmpty else {
                    SBJAIGuidedRequestTrace.record("guided.interpretation preflight rejected before submission: even an empty declaration projection requires \(tokens + instructionTokens) input tokens; reserved budget \(budget.inputLimit).")
                    throw SBJAIInterpretationError.contextTooSmall
                }
                if !compact {
                    compact = true
                    SBJAIGuidedRequestTrace.record("Interpretation projection: compact metadata before removing addresses.")
                } else {
                    let reduced = request.reducingProjection(visible, by: max(1, visible.count / 4))
                    guard reduced.count < visible.count else {
                        SBJAIGuidedRequestTrace.record("Preflight rejected: required reference, discovery or navigation rows cannot fit.")
                        throw SBJAIInterpretationError.contextTooSmall
                    }
                    visible = reduced
                }
                prompt = try request.prompt(declarations: visible, compact: compact)
            }
        }
        try SBJAIGuidedDeadline.check()
        SBJAIGuidedRequestTrace.record("Provider projection after budgeting: \(visible.count) of \(request.declarations.count) host declarations (\(request.catalogCount) catalog total); \(request.declarations.count - visible.count) removed.")
        SBJAIGuidedRequestTrace.recordJSON("Actual provider projection addresses in ID order", visible.map(\.address))
        SBJAIGuidedRequestTrace.record("Projection representation: numbered JSON rows; compact=\(compact); prompt UTF-8 bytes=\(prompt.utf8.count).")
        let session = LanguageModelSession(model: model, tools: [], instructions: request.instructions)
        let generated = try await SBJAIGuidedRequestTrace.generate("guided.interpretation", instructions: request.instructions, prompt: prompt, capacity: capacity, promptTokens: measuredPromptTokens, instructionTokens: instructionTokens) {
            try await session.respond(to: prompt, generating: SBJAppleReasoningDecision.self, options: generationOptions(limit: 384)).content
        }
        SBJAIGuidedRequestTrace.record("Raw decoded model decision: responseMode=\(generated.responseMode.rawValue), action=\(generated.action.rawValue), declarationID=\(generated.declarationID), value=\(String(reflecting: generated.value)), detail=\(String(reflecting: generated.detail)), pageOffset=\(String(describing: generated.pageOffset))")
        try SBJAIGuidedDeadline.check()
        guard let action = SBJAIReasoningDecision.Action(rawValue: generated.action.rawValue) else { throw SBJAIInterpretationError.incompatibleOperation }
        let discovery = action == .inspectStructure || action == .discoverMembers
        let purpose = discovery ? "" : String(generated.detail.prefix(action == .respond || action == .requestClarification ? 1200 : 240))
        let pageOffset = discovery ? (generated.pageOffset ?? 0) : nil
        let value = action == .mutateValue || action.methodIntent != nil ? generated.value : ""
        // A pathless action does not refer to a declaration, even when a model
        // echoes a contextual row number. Preserve the raw ID in diagnostics.
        let id = [.respond, .requestClarification, .searchStructure].contains(action) ? 0 : generated.declarationID
        let path = id > 0 && id <= visible.count ? visible[id - 1].path : []
        var members: [String] = []
        var exactMemberPositions = Set<Int>()
        let promptTokens: Int?
        if let measuredPromptTokens { promptTokens = measuredPromptTokens } else { promptTokens = try await model.tokenCount(for: prompt) }
        do {
            let positions = try request.selectionPositions(action: action, declarationID: id, visible: visible)
            // A fresh session for each required member slot. No member fields exist in the
            // declaration schema; the model cannot accidentally supply one for a scalar.
            guard positions.count <= 6 else { throw SBJAIInterpretationError.contextTooSmall }
            for position in positions {
                try SBJAIGuidedDeadline.check()
                let parent = Array(path.prefix(position - 1))
                // Only unresolved slots reach this language-model pass. Earlier
                // selected concrete keys are address context, not inferred references.
                let declaration = visible[id - 1]
                var prior: [String] = []
                var supplied = members.makeIterator()
                for slot in declaration.memberPositions where slot < position {
                    let component = declaration.address[slot - 1]
                    if component == "*" { if let member = supplied.next() { prior.append(member) } }
                    else { prior.append(component) }
                }
                let input = try JSONEncoder().encode(MemberInput(question: request.expression, path: declaration.address,
                    parent: Array(declaration.address.prefix(position - 1)), previousMembers: prior, parentKind: request.declaration(at: parent)?.kind, feedback: request.feedback, conversation: request.conversation.synthesisContext.promptData.isEmpty ? nil : request.conversation.synthesisContext.promptData, historicalAddresses: request.historicalAddresses))
                let memberPrompt = String(decoding: input, as: UTF8.self)
                let memberInstructions = request.domain + "\n" + SBJAIWorkflowInstructions.member
                let memberInstructionTokens = capacity == nil ? nil : try await model.tokenCount(for: Instructions { memberInstructions })
                let memberPromptTokens = memberInstructionTokens == nil ? nil : try await model.tokenCount(for: memberPrompt)
                if let capacity, let instructions = memberInstructionTokens,
                   let tokens = memberPromptTokens, !SBJAppleGuidedBudget(capacity: capacity, responseLimit: 96, structured: true).fits(instructions: instructions, prompt: tokens) {
                    throw SBJAIInterpretationError.contextTooSmall
                }
                try SBJAIGuidedDeadline.check()
                let memberSession = LanguageModelSession(model: model, tools: [], instructions: memberInstructions)
                let member = try await SBJAIGuidedRequestTrace.generate("guided.member", instructions: memberInstructions, prompt: memberPrompt, capacity: capacity, promptTokens: memberPromptTokens, instructionTokens: memberInstructionTokens) {
                    try await memberSession.respond(to: memberPrompt, generating: SBJAppleMemberExpression.self, options: generationOptions(limit: 96)).content
                }
                SBJAIGuidedRequestTrace.record("Raw decoded member expression for slot \(position): \(String(reflecting: member.expression)); kind: \(member.kind.rawValue)")
                try SBJAIGuidedDeadline.check()
                if member.kind == .exactKey { exactMemberPositions.insert(position) }
                members.append(member.expression)
                guard member.expression.utf8.count <= 512, !member.expression.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, member.expression != "*" else { throw SBJAIInterpretationError.invalidSelectors }
            }
            let decision = try request.numberedDecision(action: action, declarationID: id,
                members: members, value: value, detail: purpose, responseMode: SBJAIReasoningDecision.ResponseMode(rawValue: generated.responseMode.rawValue), exactMemberPositions: exactMemberPositions, visible: visible, pageOffset: pageOffset)
            try request.validate(decision, visible: visible)
            return .init(declarationID: generated.declarationID, rawMembers: members, decision: decision,
                         visiblePaths: visible.map(\.address), promptTokens: promptTokens, instructionTokens: instructionTokens, validationError: nil)
        } catch is CancellationError { throw CancellationError() }
        catch let error as SBJAIGuidedDeadline.Expired { throw error }
        catch {
            return .init(declarationID: generated.declarationID, rawMembers: members,
                         decision: .init(action: action, path: path, selectors: [], value: value, detail: purpose, pageOffset: pageOffset),
                         visiblePaths: visible.map(\.address), promptTokens: promptTokens,
                         instructionTokens: instructionTokens, validationError: String(describing: error))
        }
    }
}

@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
extension SBJAppleGuidedInterpretation: SBJAIGuidedDiagnosticInterpretation {
    func interpretForExecution(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
        let observation = try await observe(request)
        if let error = observation.validationError {
            throw SBJAIGuidedValidationFailure(decision: observation.decision, reason: error, rawMembers: observation.rawMembers)
        }
        try request.validate(observation.decision, visible: request.declarations.filter { observation.visiblePaths.contains($0.address) })
        return observation.decision
    }
}
/// Opt-in experimental typed replacement extraction. The default adapter keeps
/// combined operation/declaration/value interpretation.
@available(iOS 27.0, macOS 27.0, macCatalyst 27.0, visionOS 27.0, *)
@MainActor
struct SBJAppleTypedMutationInterpretation: SBJAIGuidedMutationExtraction {
    let adapter: SBJAppleGuidedInterpretation
    func interpret(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
        try await adapter.interpret(request)
    }
    func interpretForExecution(_ request: SBJAIInterpretationRequest) async throws -> SBJAIReasoningDecision {
        try await adapter.interpretForExecution(request)
    }
    func replacementForExecution(_ request: SBJAIInterpretationRequest, decision: SBJAIReasoningDecision,
                                 resolvedPath: [String], currentEvidence: String) async throws -> String {
        guard let target = request.declaration(at: decision.path), target.writable else { throw SBJAIInterpretationError.editingDisabled }
        return try await adapter.replacement(request: request, target: target, members: decision.selectors.map(\.expression), currentEvidence: currentEvidence, resolvedPath: resolvedPath, capacity: try await adapter.model.contextCapacity())
    }
}
#endif
