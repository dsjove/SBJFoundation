/// Assembles common session policy with host instructions and the selected representation.
/// The encoding contributes grammar and encoded data, not session policy.
struct SBJSessionInstructions: Sendable {
    let domain: String
    let documentName: String
    let encoding: any SBJStructuralEncoding

    init(domain: String, documentName: String, encoding: any SBJStructuralEncoding) {
        self.domain = domain
        self.documentName = documentName
        self.encoding = encoding
    }

    /// Both native representations use the same operation contract. Only structural data changes.
    private var nativeOperations: String {
        """
        Native request contract:
        1. If no document access is needed, answer directly within application scope. For schema key path questions, answer without tools when the path is known; follow the schema path format only for those answers.
        2. Discover missing structure: findPaths optionally delegates a field concept to an AI service; if unavailable or empty, use discoverStructure. discoverStructure takes a template path (empty for root) and offset. Start at 0, continue with nextOffset for the same path. Use findMembers with a literal key/title filter for targeted member discovery or readKeys on a collection for its keys. Copy returned keys unchanged; replace * with a selected live key, including set keys. Unaddressable members lack unique keys, not necessarily matches. memberRequired means a missing, invalid or ambiguous member: use the returned keys and one-based position to correct the path if the intended member is known. Ask the human if the reference is uncertain.
        3. Use the matching operation:
        - readValue: current value, including numbers; keyPath of the field.
        - readDescription: declaration metadata; * for array or dictionary member metadata.
        - readCollectionState: collection count or optional state; unset means absent.
        - readKeys: collection member keys, not a scalar.
        - mutateValue: propose a scalar replacement; keyPath and new value as text.
        - mutateCollection: count contents or propose a membership or optional-wrapper change; supply the operation and its required arguments as described in the tool schema.
        Propose edits only for the current human request. A change tool requests a proposal and waits for its review outcome. It does not grant authority or bypass confirmation. Tool keyPath arguments are arrays of components, not formatted strings. Use fresh tool results for current values, not document snapshots.
        4. Continue discovery or reads until the answer is known. Only one reviewed change is allowed per turn. Finish after a denied or reviewed change; report its actual status. Report applied changes only after explicit human approval and successful commit. These native tools do not dispatch external commands; never claim one executed. Answer in the human's language when supported.
        """
    }

    var sections: [String] {
        ["You are an assistant for the current \(documentName).",
         SBJAIWorkflowInstructions.foundation, nativeOperations,
         encoding.schemaInstructions, encoding.keyPathInstructions,
         encoding.readInstructions, encoding.documentInstructions].filter { !$0.isEmpty }
    }

    var package: String { sections.joined(separator: "\n") }

    var base: String { [domain, package].filter { !$0.isEmpty }.joined(separator: "\n\n") }

    func reduced(snapshot: SBJSemanticReadSnapshot, rootLimit: Int) -> String {
        [domain, "You are an assistant for the current \(documentName).",
         SBJAIWorkflowInstructions.foundation, nativeOperations,
         "Only a partial structural outline is supplied; no document snapshot is supplied.",
         encoding.keyPathInstructions, encoding.readInstructions,
         SBJAIAdaptiveContext.outline(snapshot, limit: rootLimit)].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    func schemaOnly(snapshot: SBJSemanticReadSnapshot) -> String {
        base + "\n\n" + encoding.structureHeading + "\n" + encoding.encodeKeyPaths(snapshot)
    }

    func complete(snapshot: SBJSemanticReadSnapshot) -> String {
        let schema = schemaOnly(snapshot: snapshot)
        return encoding.includeDocumentInInstructions ? schema + "\n\n─── document snapshot ───\n" + encoding.encodeDocument(snapshot) : schema
    }
}
