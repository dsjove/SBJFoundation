import Foundation
import SBJStructure
import SBJLocalization

/// A nil failure denotes the initial state or an intentional disconnect.
@SBJStructure(hasContent: false)
public enum ConnectionState: Hashable, Sendable {
	case disconnected(ConnectionError? = nil)
	case connecting(ConnectionProgress = .initiating)
	case connected

	private static let disconnectedNomenclature = IoTNomenclature.iotDisconnected
	private static let connectingNomenclature = IoTNomenclature.iotConnecting
	private static let connectedNomenclature = IoTNomenclature.iotConnected

	public var isDisconnected: Bool {
		if case .disconnected = self { return true }
		return false
	}
}

/// Transports may skip phases. Progress conveys no additional readiness requirements.
@SBJStructure
public enum ConnectionProgress: String, Hashable, Sendable {
	case initiating
	case establishing
	case discovering
	case configuring

	private static let initiatingNomenclature = IoTNomenclature.iotConnecting
	private static let establishingNomenclature = IoTNomenclature.iotLinkEstablishing
	private static let discoveringNomenclature = IoTNomenclature.iotLinkDiscovering
	private static let configuringNomenclature = IoTNomenclature.iotLinkConfiguring
}

/// A transport-independent reason and a value snapshot of the underlying error.
@SBJStructure
public struct ConnectionError: LocalizedError, Hashable, Sendable {
	@SBJStructure
	public enum Reason: String, Hashable, Sendable {
		case unavailable
		case permissionDenied
		case deviceUnavailable
		case timedOut
		case connectionFailed
		case incompatibleDevice
		case discoveryFailed
		case connectionLost

		private static let unavailableNomenclature = IoTNomenclature.iotLinkUnavailable
		private static let permissionDeniedNomenclature = IoTNomenclature.iotLinkPermissionDenied
		private static let deviceUnavailableNomenclature = IoTNomenclature.iotLinkDeviceUnavailable
		private static let timedOutNomenclature = IoTNomenclature.iotLinkTimedOut
		private static let connectionFailedNomenclature = IoTNomenclature.iotLinkConnectionFailed
		private static let incompatibleDeviceNomenclature = IoTNomenclature.iotLinkIncompatibleDevice
		private static let discoveryFailedNomenclature = IoTNomenclature.iotLinkDiscoveryFailed
		private static let connectionLostNomenclature = IoTNomenclature.iotLinkConnectionLost
	}

	public let reason: Reason
	public let progress: ConnectionProgress?
	public let domain: String?
	public let code: Int?
	@SBJFieldPresentation(exclude: true)
	public let diagnostic: String?

	private static let reasonNomenclature = IoTNomenclature.iotLinkReason
	private static let progressNomenclature = IoTNomenclature.iotLinkProgress
	private static let domainNomenclature = #SBJAutoNomenclature(summary: "Underlying error domain, when supplied.")
	private static let codeNomenclature = #SBJAutoNomenclature(summary: "Underlying error code, when supplied.")
	private static let diagnosticNomenclature = #SBJAutoNomenclature(summary: "Underlying diagnostic text; not the user-facing connection status.")

	public init(
		_ reason: Reason,
		progress: ConnectionProgress? = nil,
		underlying: (any Error)? = nil
	) {
		self.reason = reason
		self.progress = progress
		let source = underlying.map { $0 as NSError }
		domain = source?.domain
		code = source?.code
		diagnostic = source?.localizedDescription
	}

	@SBJExclude
	public var errorDescription: String? { presentedValue }
}
