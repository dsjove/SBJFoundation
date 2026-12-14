import Foundation

/// Records preparation observations before any potentially failing resource check.
/// The owning assistant scopes the sink to its current operation and conversation.
@MainActor
final class SBJPreparationAudit {
    private var measurements: [String] = []
    private let sink: @MainActor (SBJAIAudit.Event.Kind, String) -> Void

    init(sink: @escaping @MainActor (SBJAIAudit.Event.Kind, String) -> Void) { self.sink = sink }

    func record(_ kind: SBJAIAudit.Event.Kind, _ payload: String) { sink(kind, payload) }

    func metric(_ name: String, _ value: Int?) {
        measurements.append("\(name): \(value.map(String.init) ?? "unknown")")
    }

    /// Flush at a stage boundary, including failure exits. Keep the existing
    /// audit event format; each payload contains one logical group of metrics.
    func flush(_ stage: String) {
        guard !measurements.isEmpty else { return }
        let payload = stage + ":\n" + measurements.joined(separator: "\n")
        measurements.removeAll(keepingCapacity: true)
        sink(.resourceMeasurement, payload)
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

    func recordRegistration(_ configuration: SBJAIProviderSessionConfiguration) {
        record(.lifecycle, "Prepared registration candidate (not a created session):\n" + configuration.auditDescription)
        metric("declaredToolCount", configuration.tools.count)
    }

    func measureRegistration(_ configuration: SBJAIProviderSessionConfiguration, model: SBJModelLifecycle) async throws -> Int? {
        try await measure("combinedRegistrationTokens") {
            try await model.sessionTokenCount(for: configuration, observe: { observation in
                switch observation {
                case .preparedPayload(let text): record(.lifecycle, text)
                case .resourceMeasurement(let name, let value): metric(name, value.flatMap { $0 >= 0 ? $0 : nil })
                case .measurementFailure(let name, let reason): record(.lifecycle, "Preparation measurement \(name) unavailable: \(reason)")
                }
            })
        }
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
    func recordBudget(policy: SBJCommunicationResourcePolicy, overhead: Int?, bytes: Int, automatic: Bool, discovery: Bool) -> Bool {
        let fits = policy.fitsInitial(overhead: overhead, initialContextBytes: bytes, automatic: automatic, discovery: discovery)
        let reserve = automatic && !discovery ? policy.dialogueReserve : policy.responseReserve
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
            reason = "token budget not fully measured; initialDisclosureUTF8Bytes=\(bytes); automatic=\(automatic); discovery=\(discovery)"
        }
        flush("Initial budget")
        record(.disclosurePolicy, "Initial registration budget \(fits ? "accepted" : "rejected"): \(reason)")
        return fits
    }
}
