import IoTByJove

/// A transport can explain the evidence available after submission.
public protocol DeliveryDescribing {
	var deliveryDescription: String { get }
}

extension BLEUARTOutcome: DeliveryDescribing {
	public var deliveryDescription: String {
		switch self {
		case .response: "Response received"
		case .sent: "Sent without acknowledgment"
		case .acknowledged: "Acknowledged"
		case .invalidRequest: "Invalid request"
		case .cancelled: "Cancelled"
		case .replaced: "Replaced"
		case .disconnected: "Disconnected"
		case .unavailable: "Unavailable"
		case .timedOut: "Timed out"
		case .writeFailed: "Write failed"
		case .overloaded: "Queue full"
		}
	}
}

public extension PowerChannel {
	var deliveryDescription: String {
		switch delivery {
		case .idle: "No request"
		case .pending: "Pending"
		case .completed(let outcome):
			(outcome as? any DeliveryDescribing)?.deliveryDescription ?? "Request completed"
		}
	}
}
