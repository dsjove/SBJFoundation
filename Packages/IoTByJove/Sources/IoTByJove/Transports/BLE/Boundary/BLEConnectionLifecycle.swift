import CoreBluetooth
import Foundation

/// Records steps the driver already performs. A discovery failure survives
/// cancellation of the physical link, including a nil disconnect error.
enum BLEConnectionLifecycle {
	case preparing(ConnectionProgress)
	case ready
	case failed(ConnectionError)

	var progress: ConnectionProgress? {
		switch self {
		case .preparing(let stage): stage
		case .ready: nil
		case .failed(let error): error.progress
		}
	}

	func terminalFailure(
		_ error: Error?,
		availability: ConnectionError.Reason?,
		closing: Bool
	) -> ConnectionError? {
		if case .failed(let original) = self { return original }
		return closing ? nil : failure(error, availability: availability)
	}

	func failure(_ error: Error?, availability: ConnectionError.Reason? = nil) -> ConnectionError {
		if case .failed(let failure) = self { return failure }
		let reason: ConnectionError.Reason
		if let availability {
			reason = availability
		} else if let error = error as? CBError, error.code == .connectionTimeout {
			reason = .timedOut
		} else {
			reason = progress == nil ? .connectionLost : .connectionFailed
		}
		return ConnectionError(reason, progress: progress, underlying: error)
	}
}
