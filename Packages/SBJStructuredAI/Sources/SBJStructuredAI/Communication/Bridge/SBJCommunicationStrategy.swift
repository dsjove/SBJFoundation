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
        SBJToolGuidance(tools: tools).text + "\nUse the supplied tools directly for missing structural knowledge or current application evidence. Continue from tool results toward the User's request. Do not describe a planned tool call or ask the User for its structural arguments in place of making it. Use natural language for answers and genuine User clarification."
    }
}

struct SBJGuidedCommunication: SBJCommunicationStrategy {
    var mode: SBJAICommunication { .guided }
    func guidance(tools: [SBJStructuralTool]) -> String {
        SBJToolGuidance(tools: tools).text + "\nChoose one structural operation with its declared arguments when structural knowledge or evidence is missing. Choose response only to answer with sufficient information or ask about genuinely unclear User intent or a required decision. Do not combine them."
    }
}

private struct SBJToolGuidance {
    let tools: [SBJStructuralTool]
    var text: String {
        var rules = ["Use only the registered tool names and declared argument fields. Declaration IDs are catalog ordinals from supplied evidence. Copy IDs exactly. Page offset starts at 0; use the returned next offset. Prefer small pages (1–8 records). A resourceLimit means request smaller pages or more focused evidence. A receipt with detailsOmitted still has its stated authoritative status; obtain current values using reads, not by repeating the operation. Never treat a failure or truncated result as complete evidence."]
        if tools.contains(.discover) {
            rules.append("discover: when the target declaration is unknown, action roots lists top-level declarations; inspect takes declarationID and optional facets; children and descendants take declarationID; match takes explicit components of structural keys. Request nomenclature facet on inspect to get full declared meaning. No current values in discovery.")
        }
        if tools.contains(.resolve) || tools.contains(.read) || tools.contains(.calculate) {
            rules.append("Select with declarationID and members, or with exact referenceIDs previously returned by resolve. Each member selector binds the zero-based index of a member step in the canonical path, including virtual dictionary member steps. Kinds: identity/title (text), ordinal (ordinal, zero-based), dictionaryKey (key), all (explicit wildcard), fieldEquals (fieldID and key), fieldContains (fieldID and text). Literal keys and titles are never wildcards. If memberRequired or ambiguousSelection, examine the returned candidates and choose explicitly or ask the User. Re-resolve stale references. Use current evidence for current facts; previous answers are not authoritative runtime state.")
        }
        if tools.contains(.resolve) {
            rules.append("resolve: history=true with only offset/limit pages previously delivered reference addresses. Use it when earlier context was omitted or replaced. History is not live value evidence; expired references cannot be reused. Resolve or read current targets explicitly, and rediscover after revision changes.")
        }
        if tools.contains(.read) {
            rules.append("read: projection value for a leaf; count for collection size; children for member identities or fields; presence for optional state; description for declared runtime description; properties with explicit descendant propertyIDs for multiple leaves. Avoid composite root reads. A children page requires one selected parent.")
        }
        if tools.contains(.calculate) || tools.contains(.command) {
            rules.append("Method arguments: one receiver, exact sourceName, ordered parameterTypes and parameterLabels (empty label means nil), returnType, ordered arguments. For typed literals use kind and string value: null (empty string), bool (true/false), signed, unsigned, number, decimal, text, date (Unix seconds), url, data (base64). Do not use declared default expressions as operands.")
        } else if tools.contains(.read) || tools.contains(.resolve) {
            rules.append("For typed selector keys use kind and literal string value; never infer type from a string.")
        }
        if tools.contains(.calculate) || tools.contains(.command) || tools.contains(.mutate) {
            rules.append("Each operand is an object with kind and string value. Scalar kinds: null (empty), bool (true/false), signed, unsigned, number, decimal, text, date (Unix seconds), url, data (base64). Composite value strings contain JSON: array is a list of typed operands; object is a list of {name,value} records with exact declared property names and typed operand values; dictionary is a list of {key,value} records with typed operands; enumeration is {caseName,payload}, with payload a list of {name,value} records. Use only declared types and supported constructors. Do not invent fields or omit required arguments.")
        }
        if tools.contains(.command) {
            rules.append("command: use only an externalCommand method, with the exact receiver and signature. Await host authorization. Dispatched does not mean executed. Never retry an uncertain command.")
        }
        if tools.contains(.mutate) {
            rules.append("mutate: first resolve each target to one current reference ID. Submit operations as an array; each has referenceID, operation, operands (typed operand array). Supported names: assign, toggle, increase, decrease, multiply, divide, advanceDate (seconds), appendText, prependText, removeText, replaceText, append, appendDefault, insert, remove, replace, move, duplicate, clear, putKey, insertKey, replaceKey, removeKey, insertMember, replaceMember, removeMember, setOptional, initializeOptional, clearOptional, method. Supply index for insert/move; memberIdentity for remove/replace/move/duplicate/replaceMember/removeMember, copied from current evidence. Dictionary operands are key then value, or key alone for removal. Methods require exact sourceName, parameterTypes, parameterLabels, returnType. Empty operands for operations with no value. A proposal is not a commit; await host review. Never repeat a mutation because acknowledgment is missing.")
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
