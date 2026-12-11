import Foundation

/// Reusable presentation switches. A host can expose only the controls it wants.
public struct SBJAssistantViewOptions: Sendable, Equatable {
	public let hasSpeechToggle: Bool
	public let hasMicrophoneToggle: Bool
	public let hasDiagnostics: Bool
	public let hasShareDialog: Bool
	/// Exposes the feedback button and sheet; does not enable diagnostic collection.
	public let hasFeedbackDialog: Bool
	public let simpleCommands: Bool
	/// Exposes the destructive, confirmation-protected session reset control.
	public let hasResetButton: Bool

	public init(
		hasSpeechToggle: Bool = false,
		hasMicrophoneToggle: Bool = false,
		hasDiagnostics: Bool = false,
		hasShareDialog: Bool = false,
		hasFeedbackDialog: Bool = false,
		simpleCommands: Bool = true,
		hasResetButton: Bool = false
	) {
#if canImport(Speech) && canImport(AVFoundation) && !os(watchOS) && !os(tvOS)
		self.hasSpeechToggle = hasSpeechToggle
		self.hasMicrophoneToggle = hasMicrophoneToggle
#else
		self.hasSpeechToggle = false
		self.hasMicrophoneToggle = false
#endif
		self.hasDiagnostics = hasDiagnostics
#if os(tvOS)
		self.hasShareDialog = false
#else
		self.hasShareDialog = hasShareDialog
#endif
		self.hasFeedbackDialog = hasFeedbackDialog
		self.simpleCommands = simpleCommands
		self.hasResetButton = hasResetButton
	}
}

