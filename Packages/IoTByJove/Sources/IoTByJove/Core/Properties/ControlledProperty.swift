//
//  ControlledProperty.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25
//

import Foundation
import Observation
import SBJStructure
import SBJLocalization

@MainActor
public protocol ControlRequesting: Identifiable, AnyObject {
	associatedtype Published

	var id: UUID { get }
	var control: Published { get set }
}

@SBJStructure
public enum FeedbackOrigin: Sendable, Equatable {
	case unavailable
	case local
	case returned
	case received

	public static let unavailableNomenclature = #SBJAutoNomenclature(summary: "No decoded feedback is available.")
	public static let localNomenclature = #SBJAutoNomenclature(summary: "Feedback originates in local state, not hardware.")
	public static let returnedNomenclature = #SBJAutoNomenclature(summary: "Feedback returned by the control operation.")
	public static let receivedNomenclature = #SBJAutoNomenclature(summary: "Feedback received from the device.")
}

@MainActor
public protocol ControlledProperty: ControlRequesting {
	var feedback: Published { get }
	var feedbackOrigin: FeedbackOrigin { get }
	func reset()
}

public extension ControlledProperty {
	/// A legacy conformer must explicitly identify the source of its feedback.
	var feedbackOrigin: FeedbackOrigin { .unavailable }
	var reportedFeedback: Published? { feedbackOrigin == .received ? feedback : nil }
}

@MainActor
@Observable
@SBJStructure
public final class LocalControlledProperty<Published>: ControlledProperty {
	@SBJExcludeFromStructuralEquivalence
	public nonisolated let id = UUID()
	public var feedbackOrigin: FeedbackOrigin { .local }

	public static var controlNomenclature: SBJNomenclature { IoTNomenclature.iotControl }
	public static var feedbackNomenclature: SBJNomenclature { IoTNomenclature.iotFeedback }
	public static var feedbackOriginNomenclature: SBJNomenclature {
		.init(title: "Feedback origin", summary: "Local feedback is not hardware feedback.")
	}
	public static var defaultValueNomenclature: SBJNomenclature {
		.init(title: "Default value", summary: "Value restored by reset.")
	}

	public let defaultValue: Published

	public init(defaultValue: Published) {
		self.defaultValue = defaultValue
		control = defaultValue
		feedback = defaultValue
	}

	public var control: Published {
		didSet { feedback = control }
	}

	public private(set) var feedback: Published

	public func reset() {
		control = defaultValue
	}
}

@MainActor
@Observable
@SBJStructure
public final class TransformedProperty<T: ValueTransforming>: ControlledProperty {
	public typealias Published = T.Published
	public typealias Encoded = T.Encoded

	@SBJExcludeFromStructuralEquivalence
	public nonisolated let id = UUID()
	@SBJExclude
	@SBJExcludeFromStructuralEquivalence
	public let sendControl: ((Encoded) -> Encoded?)?
	public let transformer: T
	public let defaultValue: Published

	@SBJExcludeFromStructuralEquivalence
	@ObservationIgnored private var feedbackSubscription: DeviceSubscription?
	@ObservationIgnored private var decodedLastFeedback = false

	public static var controlNomenclature: SBJNomenclature { IoTNomenclature.iotControl }
	public static var feedbackNomenclature: SBJNomenclature { IoTNomenclature.iotFeedback }
	public static var feedbackOriginNomenclature: SBJNomenclature {
		.init(title: "Feedback origin", summary: "Distinguishes returned, received and unavailable feedback.")
	}
	public static var defaultValueNomenclature: SBJNomenclature {
		.init(title: "Default value", summary: "Value restored by reset.")
	}
	public static var encodedControlNomenclature: SBJNomenclature {
		.init(title: "Encoded request", summary: "Last encoded control request used for deduplication.")
	}
	public static var encodedFeedbackNomenclature: SBJNomenclature {
		.init(title: "Encoded feedback", summary: "Last incoming or returned encoded value, even if decoding fails.")
	}

	public func sbjStructuralEquals(_ other: TransformedProperty<T>) -> Bool {
		_sbjStructuralEquals(other) && (sendControl != nil) == (other.sendControl != nil)
	}

	func retainFeedbackSubscription(_ subscription: DeviceSubscription) {
		feedbackSubscription = subscription
	}

	public private(set) var feedbackOrigin: FeedbackOrigin = .unavailable
	public private(set) var encodedControl: Encoded?
	public private(set) var encodedFeedback: Encoded?

	public init(
		sendControl: ((Encoded) -> Encoded?)?,
		transformer: T,
		defaultValue: Published
	) {
		self.sendControl = sendControl
		self.transformer = transformer
		self.defaultValue = defaultValue
		control = defaultValue
		feedback = defaultValue
	}

	public var control: Published {
		didSet { issueControl(oldValue) }
	}

	public private(set) var feedback: Published

	public func reset() {
		control = defaultValue
		encodedControl = nil
		feedback = defaultValue
		encodedFeedback = nil
		decodedLastFeedback = false
		feedbackOrigin = .unavailable
	}

	public func issueControl(_ oldValue: Published) {
		guard let sendControl, oldValue != control else { return }
		let newEncodedControl = transformer.encode(control)
		guard encodedControl != newEncodedControl else { return }

		encodedControl = newEncodedControl
		if let autoFeedback = sendControl(newEncodedControl) {
			accept(autoFeedback, origin: .returned)
		}
	}

	public func receiveFeedback(encodedValue: Encoded?) {
		guard let encodedValue else { return }
		accept(encodedValue, origin: .received)
	}

	private func accept(_ encodedValue: Encoded, origin: FeedbackOrigin) {
		if encodedValue == encodedFeedback {
			if decodedLastFeedback && origin == .received && feedbackOrigin == .returned { feedbackOrigin = .received }
			return
		}
		encodedFeedback = encodedValue
		decodedLastFeedback = false
		guard let transformedFeedback = transformer.decode(encodedValue, previous: control) else { return }
		decodedLastFeedback = true
		feedbackOrigin = origin
		feedback = transformedFeedback

		if encodedControl == nil {
			encodedControl = encodedValue
			control = transformedFeedback
		}
	}
}
