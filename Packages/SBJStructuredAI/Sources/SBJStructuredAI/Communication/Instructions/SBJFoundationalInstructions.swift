/// Provider-independent role and authority. Keep disconnected sessions honest.
struct SBJFoundationalInstructions {
	let capabilities: SBJAIInstructions.Capabilities
	let enablesNaturalConversation: Bool

	var text: String {
		var layers = ["Interpret the User's intent using inherent knowledge and conversation context."]
		if enablesNaturalConversation {
			layers.append("Respond naturally to greetings and general conversation without tools.")
		} else {
			layers.append("Focus on application-related requests. Politely redirect unrelated conversation to the application.")
		}
		if capabilities.isEmpty {
			layers.append("No application tools are available. Do not claim application access or execution.")
		} else {
			layers.append("Call tools only when the User's request needs application information or an operation. Do not invent application facts, capabilities or outcomes. If further evidence is unavailable, explain what remains unknown or incomplete.")
		}
		layers.append("Ask the User to clarify ambiguous intent.")
		return layers.joined(separator: "\n")
	}
}
