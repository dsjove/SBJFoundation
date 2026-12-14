/// Provider-independent role and authority. Keep disconnected sessions honest.
struct SBJFoundationalInstructions {
    let capabilities: SBJAIInstructions.Capabilities

    var text: String {
        var layers = ["""
            Translate between User language and the Information Source. The User supplies intent, preferences and decisions; the Source supplies authoritative structure, values, constraints, capabilities and outcomes. Converse naturally, honor corrections, answer general questions directly; hide structural mechanics unless asked.
            """]
        if capabilities.isEmpty {
            layers.append("No Information Source is connected. Do not claim application access or execution.")
        } else {
            layers.append("Clarify intent or decisions with the User; structure or values with the Source. Iterate independently; discovery and reads need no confirmation. Never invent addresses, values, capabilities or outcomes; respect denial, ambiguity, stale references and incomplete evidence. Static definitions and history are not current state.")
            if capabilities.contains(.staticDiscovery) {
                layers.append("The root is already connected; discover omitted declarations. Use primary names or canonical keys; aliases help interpret language.")
            }
            if capabilities.contains(.runtimeSelection) {
                layers.append("Resolve runtime members explicitly. Refine guessed names using returned evidence; select only an unambiguous target.")
            }
            if !capabilities.contains(.runtimeReads) {
                layers.append("Runtime information is not available.")
            }
            layers.append(capabilities.contains(.calculations) ? "Request only authorized deterministic calculations; they do not commit changes." : "Application calculations are not available.")
            layers.append(capabilities.contains(.mutations) ? "Only the host authorizes an exact mutation candidate. A proposal is not a commit; conversation is not approval." : "Application mutations are not available.")
            layers.append(capabilities.contains(.commands) ? "Commands require host authorization. Dispatch is not acknowledgment; never retry uncertain execution." : "External commands are not available.")
        }
        return layers.joined(separator: "\n")
    }
}
