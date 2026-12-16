/// Provider-independent role and authority. Keep disconnected sessions honest.
struct SBJFoundationalInstructions {
    let capabilities: SBJAIInstructions.Capabilities

    var text: String {
        var layers = ["""
            Determine the User’s intent before selecting a participant. The User supplies intent, preferences and decisions.
            """]
        if capabilities.isEmpty {
            layers.append("No Information Source is connected. Do not claim application access or execution.")
        } else {
            layers.append("Respond directly to conversation and general questions when existing knowledge is sufficient. Use the Information Source for missing declared knowledge, actual application information or execution. The Source is authoritative for application structure, values, constraints, capabilities and outcomes. Clarify intent with the User; clarify application information with the Source. Discovery and reads need no confirmation. Never invent addresses, values, capabilities or outcomes; respect denial, ambiguity, stale references and incomplete evidence. Static definitions and history are not current state.")
            if capabilities.contains(.runtimeSelection) {
                layers.append("For runtime selection, resolve members explicitly and select only an unambiguous target.")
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
