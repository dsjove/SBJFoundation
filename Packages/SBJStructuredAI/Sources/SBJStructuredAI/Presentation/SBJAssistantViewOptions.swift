public struct SBJAssistantViewOptions: Sendable, Equatable {
    public let hasSpeechToggle: Bool
    public let hasMicrophoneToggle: Bool
    public let hasDiagnostics: Bool
    public let hasShareDialog: Bool
    public let hasFeedbackDialog: Bool
    public let simpleCommands: Bool
    public let hasResetButton: Bool
    public let allowsTextInput: Bool
    public let hasSearch: Bool

    public init(
		hasSpeechToggle: Bool = true,
		hasMicrophoneToggle: Bool = true,
		hasDiagnostics: Bool = true,
		hasShareDialog: Bool = true,
		hasFeedbackDialog: Bool = true,
		simpleCommands: Bool = true,
		hasResetButton: Bool = true,
		allowsTextInput: Bool = true,
		hasSearch: Bool = false
	) {
        self.hasSpeechToggle = hasSpeechToggle
        self.hasMicrophoneToggle = hasMicrophoneToggle
        self.hasDiagnostics = hasDiagnostics
        self.hasShareDialog = hasShareDialog
        self.hasFeedbackDialog = hasFeedbackDialog
        self.simpleCommands = simpleCommands
        self.hasResetButton = hasResetButton
        self.allowsTextInput = allowsTextInput
        self.hasSearch = hasSearch
    }

    public init(showsAudit: Bool, allowsTextInput: Bool = true) {
        self.init(hasDiagnostics: showsAudit, allowsTextInput: allowsTextInput)
    }
}
