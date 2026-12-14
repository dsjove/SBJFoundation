public struct SBJAssistantViewOptions: Sendable, Equatable {
    public let hasSpeechToggle: Bool
    public let hasMicrophoneToggle: Bool
    public let hasDiagnostics: Bool
    public let hasShareDialog: Bool
    public let hasFeedbackDialog: Bool
    public let simpleCommands: Bool
    public let hasResetButton: Bool
    public let allowsTextInput: Bool

    public init(hasSpeechToggle: Bool = false, hasMicrophoneToggle: Bool = false,
                hasDiagnostics: Bool = false, hasShareDialog: Bool = false,
                hasFeedbackDialog: Bool = false, simpleCommands: Bool = true,
                hasResetButton: Bool = false, allowsTextInput: Bool = true) {
        self.hasSpeechToggle = hasSpeechToggle
        self.hasMicrophoneToggle = hasMicrophoneToggle
        self.hasDiagnostics = hasDiagnostics
        self.hasShareDialog = hasShareDialog
        self.hasFeedbackDialog = hasFeedbackDialog
        self.simpleCommands = simpleCommands
        self.hasResetButton = hasResetButton
        self.allowsTextInput = allowsTextInput
    }

    public init(showsAudit: Bool, allowsTextInput: Bool = true) {
        self.init(hasDiagnostics: showsAudit, allowsTextInput: allowsTextInput)
    }
}
