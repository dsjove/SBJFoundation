/// One capability decision for instructions and future tool registration.
/// Do not inspect host data when the structural connection is absent.
@MainActor
struct SBJConnectedCapabilities {
    let available: SBJAIInstructions.Capabilities

    init<Root>(host: SBJAIHost<Root>, connected: SBJAIInstructions.Capabilities) {
        guard !connected.isEmpty, host.schemaType != nil else { available = []; return }
        var result = connected.intersection([.staticDiscovery])
        let runtime = connected.intersection([.runtimeSelection, .runtimeReads, .calculations, .mutations, .commands])
        if !runtime.isEmpty, host.supportsRuntimeAccess, let document = host.readDocument() {
            result.formUnion(connected.intersection([.runtimeSelection, .runtimeReads, .calculations]))
            if host.mutationEnabled, document.allowsEditing {
                result.formUnion(connected.intersection([.mutations]))
            }
            if host.supportsCommands { result.formUnion(connected.intersection([.commands])) }
        }
        available = result
    }
}
