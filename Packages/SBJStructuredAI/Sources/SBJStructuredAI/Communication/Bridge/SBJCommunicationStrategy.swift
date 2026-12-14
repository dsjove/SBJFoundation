import Foundation

/// Communication strategy owns the model-facing contract, never structural
/// resolution. Both strategies register exactly the same capability-gated tools.
protocol SBJCommunicationStrategy: Sendable {
    var mode: SBJAICommunication { get }
    func guidance(tools: [SBJStructuralTool]) -> String
    func examples(tools: [SBJStructuralTool]) -> String
}

struct SBJAutonomousCommunication: SBJCommunicationStrategy {
    var mode: SBJAICommunication { .autonomous }
    func guidance(tools: [SBJStructuralTool]) -> String {
        SBJToolGuidance(tools: tools).text + "\nCall tools directly; do not narrate planned calls or ask the User for structural arguments. Continue until you can answer or need linguistic clarification."
    }
}

struct SBJGuidedCommunication: SBJCommunicationStrategy {
    var mode: SBJAICommunication { .guided }
    func guidance(tools: [SBJStructuralTool]) -> String {
        SBJToolGuidance(tools: tools).text + "\nChoose one tool operation or one User response, never both. Respond only with sufficient evidence or a genuine clarification or decision request."
    }
}

private struct SBJToolGuidance {
    let tools: [SBJStructuralTool]
    var text: String {
        var rules = ["Use declared arguments and exact issued IDs. Start offset at 0; follow continuation. Prefer pages of 1–8; narrow on resourceLimit."]
        if tools.contains(.discover) {
            rules.append("discover: match ordered primary names or canonical keys, not aliases or sentences. Refine using ranked paths and unrecognized components. Inspect for declared meaning and constraints; candidates are not runtime addresses.")
        }
        if tools.contains(.resolve) || tools.contains(.read) || tools.contains(.calculate) || tools.contains(.command) {
            rules.append("Select by declarationID with members or issued referenceIDs. stepIndex is the zero-based canonical path index of a member step, including virtual dictionary members. identity/title use text; ordinal is zero-based; dictionaryKey uses key; fieldEquals uses fieldID/key; fieldContains uses fieldID/text; all is explicit. Literal names are not wildcards. Refine on memberRequired or ambiguousSelection; re-resolve stale references.")
        }
        if tools.contains(.resolve) {
            rules.append("resolve: history=true with only offset/limit recovers issued addresses; expired references require rediscovery.")
        }
        if tools.contains(.read) {
            rules.append("read: prefer leaf value over composite root; children needs one parent; properties needs descendant propertyIDs.")
        }
        if tools.contains(.calculate) || tools.contains(.command) {
            rules.append("Methods: one receiver, exact sourceName, ordered parameterTypes and parameterLabels (empty means nil), returnType and arguments. Never use default expressions as operands.")
        }
        if tools.contains(.read) || tools.contains(.resolve) {
            rules.append("Selector keys use explicit kind and literal string value.")
        }
        if tools.contains(.calculate) || tools.contains(.command) || tools.contains(.mutate) {
            rules.append("Operands: {kind,value} with string value. null=empty, bool=true/false, date=Unix seconds, data=base64. Composite strings are JSON: array=[operand], object=[{name,value}], dictionary=[{key,value}], enumeration={caseName,payload} (payload uses object records). Names are exact declared keys; nested values and dictionary keys are typed operands. Supply all required fields; use supported types/constructors.")
        }
        if tools.contains(.mutate) || tools.contains(.command) {
            rules.append("A detailsOmitted receipt retains its status; never repeat execution for details.")
        }
        if tools.contains(.command) {
            rules.append("command: externalCommand methods only; exact receiver and signature.")
        }
        if tools.contains(.mutate) {
            rules.append("mutate: resolve each target to one current referenceID. Submit operations with referenceID, operation and typed operands (empty if none). advanceDate uses seconds; index for insert/move; issued memberIdentity for remove/replace/move/duplicate/replaceMember/removeMember. Dictionary operands: key then value, key only for removal. Method signature: exact sourceName, parameterTypes, parameterLabels, returnType. Await host review when required; never repeat an unacknowledged mutation.")
        }
        return rules.joined(separator: "\n")
    }
}

extension SBJAICommunication {
    var strategy: any SBJCommunicationStrategy {
        switch self { case .autonomous: SBJAutonomousCommunication(); case .guided: SBJGuidedCommunication() }
    }
}

// Illustrations are optional and never carry required contract semantics.
extension SBJCommunicationStrategy {
    func examples(tools: [SBJStructuralTool]) -> String {
        guard tools.contains(.discover) else { return "" }
        return "Illustrative examples only (not current evidence): a greeting needs a User response; a request for available declarations can use discover with action roots."
    }
}
