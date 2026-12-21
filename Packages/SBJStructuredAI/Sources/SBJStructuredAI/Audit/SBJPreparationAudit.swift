import Foundation

/// Records preparation observations before any potentially failing resource check.
/// The owning assistant scopes the sink to its current operation and conversation.
@MainActor
final class SBJPreparationAudit {
    private var measurements: [String] = []
    private struct RecordedSections {
        let eventID: UUID
        let contents: [SBJAuditContent]
    }
    private var firstRegistration: RecordedSections?
    private var firstNativeRegistration: RecordedSections?
    private var pendingNativeContents: [SBJAuditContent] = []
    private let sink: @MainActor (SBJAIAudit.Event.Kind, String, [SBJAuditContent]) -> UUID?

    init(sink: @escaping @MainActor (SBJAIAudit.Event.Kind, String, [SBJAuditContent]) -> UUID?) { self.sink = sink }

    func record(_ kind: SBJAIAudit.Event.Kind, _ payload: String) {
        if kind == .resourceMeasurement { _ = sink(kind, payload, []) }
        else { _ = sink(kind, "", [.init(name: "", text: payload)]) }
    }

    func recordContent(_ kind: SBJAIAudit.Event.Kind, name: String, text: String) {
        _ = sink(kind, "", [.init(name: name, text: text)])
    }

    func metric(_ name: String, _ value: Int?) {
        measurements.append("\(name): \(value.map(String.init) ?? "unknown")")
    }

    /// Flush at a stage boundary, including failure exits. Keep the existing
    /// audit event format; each payload contains one logical group of metrics.
    func flush(_ stage: String) {
        flushNativeContents()
        guard !measurements.isEmpty else { return }
        let payload = stage + ":\n" + measurements.joined(separator: "\n")
        measurements.removeAll(keepingCapacity: true)
        record(.resourceMeasurement, payload)
    }

    /// Optional diagnostics must not turn an unsupported measurement into a known zero.
    func measure(_ name: String, operation: @MainActor () async throws -> Int?) async throws -> Int? {
        do {
            let count = try await operation().flatMap { $0 >= 0 ? $0 : nil }
            try Task.checkCancellation()
            metric(name, count)
            return count
        } catch {
            try Task.checkCancellation()
            if error is CancellationError { throw error }
            metric(name, nil)
            record(.lifecycle, "Preparation measurement \(name) unavailable: \(String(reflecting: error))")
            return nil
        }
    }

    func recordRegistration(_ configuration: SBJAIProviderSessionConfiguration,
                            instructions: SBJAIInstructions, initialContext: String?) -> UUID? {
        var contents = instructions.contributions.map { SBJAuditContent(name: $0.name, text: $0.text) }
        contents.append(contentsOf: configuration.tools.flatMap(\.auditContents))
        if let initialContext, !initialContext.isEmpty { contents.append(.init(name: "Prepared initial context (not submitted)", text: initialContext)) }
        metric("declaredToolCount", configuration.tools.count)
        let summary = "Prepared registration candidate (not a created session):\n" + configuration.auditRegistrationDescription
        let id = recordSections(summary: summary, contents: contents, baseline: firstRegistration)
        if firstRegistration == nil, let id { firstRegistration = .init(eventID: id, contents: contents) }
        return id
    }

    /// A candidate has an ordered list of sections. Group unchanged sections
    /// under one baseline reference and emit only the actual differences.
    /// Numbered positions disambiguate repeated labels and preserve ordering.
    private func recordSections(summary: String, contents: [SBJAuditContent], baseline: RecordedSections?) -> UUID? {
        guard let baseline else { return sink(.lifecycle, summary, contents) }
        var shared: [String] = []
        var changes: [SBJAuditContent] = []
        var positions: [String] = []
        for (index, content) in contents.enumerated() {
            let label = content.name.isEmpty ? "payload" : content.name
            positions.append("\(index + 1): \(label)")
            if let previous = baseline.contents.firstIndex(of: content) {
                shared.append("\(index + 1)→\(previous + 1)")
            } else {
                changes.append(.init(name: "Section \(index + 1) — \(label)", text: content.text))
            }
        }
        if contents == baseline.contents {
            return sink(.lifecycle, summary + "\nUnchanged sections: See audit event \(baseline.eventID.uuidString)", [])
        }
        let reference = shared.isEmpty ? "" : "\nShared sections (candidate→baseline): \(shared.joined(separator: ", ")); See audit event \(baseline.eventID.uuidString)"
        return sink(.lifecycle, summary + "\nSection order: \(positions.joined(separator: "; "))" + reference, changes)
    }

    func measureRegistration(_ configuration: SBJAIProviderSessionConfiguration, model: SBJModelLifecycle) async throws -> Int? {
        defer { flushNativeContents() }
        return try await measure("combinedRegistrationTokens") {
            try await model.sessionTokenCount(for: configuration, observe: { observation in
                switch observation {
                case .preparedPayload(let text): pendingNativeContents.append(.init(name: "", text: text))
                case .preparedContent(let name, let text): pendingNativeContents.append(.init(name: name, text: text))
                case .resourceMeasurement(let name, let value): metric(name, value.flatMap { $0 >= 0 ? $0 : nil })
                case .measurementFailure(let name, let reason): record(.lifecycle, "Preparation measurement \(name) unavailable: \(reason)")
                }
            })
        }
    }

    private func flushNativeContents() {
        guard !pendingNativeContents.isEmpty else { return }
        let contents = pendingNativeContents
        pendingNativeContents.removeAll(keepingCapacity: true)
        let id = recordSections(summary: "Observed prepared native registration (not a created session)", contents: contents, baseline: firstNativeRegistration)
        if firstNativeRegistration == nil, let id { firstNativeRegistration = .init(eventID: id, contents: contents) }
    }

    func measureInstructions(_ instructions: SBJAIInstructions, model: SBJModelLifecycle) async throws {
        for contribution in instructions.contributions {
            let count = try await measure(contribution.name + "Tokens") { try await model.tokenCount(for: contribution.text) }
            if count == nil { metric(contribution.name + "UTF8Bytes", contribution.text.utf8.count) }
        }
        let count = try await measure("combinedInstructionTextTokens") { try await model.tokenCount(for: instructions.text) }
        if count == nil { metric("instructionUTF8Bytes", instructions.text.utf8.count) }
    }

    @discardableResult
    func recordBudget(policy: SBJCommunicationResourcePolicy, overhead: Int?, bytes: Int, automatic: Bool, schema: SBJAIInitialSchema?) -> Bool {
        let fits = policy.fitsInitial(overhead: overhead, initialContextBytes: bytes, automatic: automatic, schema: schema)
        let reserve = policy.initialReserve(automatic: automatic, schema: schema)
        metric("reservedResponseTokens", policy.responseReserve)
        metric("reservedInitialTokens", reserve)
        metric("availableContextTokens", policy.evidenceTokens(overhead: overhead, occupied: nil))
        let reason: String
        if let capacity = policy.capacity, let overhead, let prompt = policy.promptTokens {
            let (input, inputOverflow) = overhead.addingReportingOverflow(prompt)
            let (required, reserveOverflow) = input.addingReportingOverflow(reserve)
            metric("initialTotalRequiredTokens", inputOverflow || reserveOverflow ? nil : required)
            metric("initialBudgetHeadroomTokens", inputOverflow || reserveOverflow ? nil : capacity - required)
            reason = "capacity=\(capacity), registrationPlusInitialContext=\(overhead), prompt=\(prompt), reserve=\(reserve)"
        } else {
            reason = "token budget not fully measured; initialDisclosureUTF8Bytes=\(bytes); automatic=\(automatic); schema=\(String(describing: schema))"
        }
        flush("Initial budget")
        record(.disclosurePolicy, "Initial registration budget \(fits ? "accepted" : "rejected"): \(reason)")
        return fits
    }
}
