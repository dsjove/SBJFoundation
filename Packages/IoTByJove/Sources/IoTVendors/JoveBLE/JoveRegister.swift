import Foundation
import IoTByJove
import Observation
import SBJStructure
import SBJLocalization

/// A feedback register never writes during subscription, decoding or teardown.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class JoveRegister<Payload: IoTSerializable> {
	public let feedbackAddress: DeviceAddress
	public let controlAddress: DeviceAddress?
	public private(set) var reported: Payload?

	@ObservationIgnored private weak var device: (any BLECharacteristicAccess)?
	@ObservationIgnored private var token: DeviceSubscription?
	private var active = true

	/// Content means a decoded observation, not a configured address or readiness.
	public var hasContent: Bool { SBJContentCheck.hasContent(reported) }

	public var hasControlAddress: Bool { controlAddress != nil }

	/// Fail closed for prospective assignments without an observed writable endpoint.
	/// Manual send retains its existing transport admission and outcome behavior.
	var canSend: Bool {
		active && device?.canWrite(controlAddress) == true
	}
	public var feedbackOrigin: FeedbackOrigin { reported == nil ? .unavailable : .received }

	private static var feedbackAddressNomenclature: SBJNomenclature {
		.init(title: "Feedback address", summary: "Address supplying decoded register observations.")
	}
	private static var controlAddressNomenclature: SBJNomenclature {
		.init(title: "Control address", summary: "Optional address for explicit writes, not authorization to write.")
	}
	private static var reportedNomenclature: SBJNomenclature {
		.init(title: "Reported value", summary: "Last completely decoded feedback payload; absent until received.", aliases: ["feedback"])
	}
	private static var canSendNomenclature: SBJNomenclature {
		.init(title: "Can send", summary: "Current observed writable endpoint, not authorization or delivery.")
	}
	private static var feedbackOriginNomenclature: SBJNomenclature {
		.init(title: "Feedback origin", summary: "Unavailable until a complete payload is decoded.")
	}
	private static var hasControlAddressNomenclature: SBJNomenclature {
		.init(title: "Has control address", summary: "A configured write address, not a connected or authorized command route.")
	}

	public init(
		device: any BLECharacteristicAccess,
		feedback: DeviceAddress,
		control: DeviceAddress? = nil
	) {
		self.device = device
		feedbackAddress = feedback
		controlAddress = control
		if let cached = device.cachedValue(for: feedback) { receive(cached) }
		token = device.sink(id: UUID(), to: feedback) { [weak self] in self?.receive($0) }
	}

	private func receive(_ data: Data) {
		var cursor = 0
		guard active, let value = try? Payload(unpack: data, &cursor), cursor == data.count else { return }
		reported = value
	}

	public func send(_ value: Payload, mode: BLEWriteMode = .withoutResponse, completion: @escaping @MainActor (BLEWriteResult) -> Void) {
		guard active, let device else { completion(.notSent(.disconnected)); return }
		guard let controlAddress else { completion(.notSent(.unsupported)); return }
		device.send(data: value.pack(), to: controlAddress, mode: mode, confirmed: completion)
	}

	/// Clear feedback on service loss without retiring the subscription.
	@SBJExclude
	public func resetFeedback() { reported = nil }

	public func invalidate() {
		active = false
		token?.cancel()
		token = nil
		resetFeedback()
	}
}
