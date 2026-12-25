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

	private static let unavailableNomenclature = #SBJAutoNomenclature(summary: "No decoded feedback is available.")
	private static let localNomenclature = #SBJAutoNomenclature(summary: "Feedback originates in local state, not hardware.")
	private static let returnedNomenclature = #SBJAutoNomenclature(summary: "Feedback returned by the control operation.")
	private static let receivedNomenclature = #SBJAutoNomenclature(summary: "Feedback received from the device.")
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
@SBJStructure(structuralEquivalence: false)
public final class LocalControlledProperty<Published>: ControlledProperty, @MainActor SBJStructuralPropertyOverlay, @MainActor SBJProspectiveInvariantCheckable {
    public static var propertyOverlay: SBJPropertyOverlay<LocalControlledProperty<Published>> { .init(value: \.feedback, write: \.control) }
    public func precheck<Value>(_ property: KeyPath<LocalControlledProperty<Published>, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\LocalControlledProperty<Published>.control as AnyKeyPath) else { throw SBJProspectiveTransactionError.unsupportedValidation }
    }

	public nonisolated let id = UUID()
	public var feedbackOrigin: FeedbackOrigin { .local }

	private static var controlNomenclature: SBJNomenclature { IoTNomenclature.iotControl }
	private static var feedbackNomenclature: SBJNomenclature { IoTNomenclature.iotFeedback }
	private static var feedbackOriginNomenclature: SBJNomenclature {
		.init(title: "Feedback origin", summary: "Local feedback is not hardware feedback.")
	}
	private static var defaultValueNomenclature: SBJNomenclature { IoTNomenclature.iotDefaultValue }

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
@SBJStructure(structuralEquivalence: false)
public final class TransformedProperty<T: ValueTransforming>: ControlledProperty, @MainActor SBJStructuralPropertyOverlay, @MainActor SBJProspectiveInvariantCheckable {
    public static var propertyOverlay: SBJPropertyOverlay<TransformedProperty<T>> { .init(read: \.availableFeedback, write: \.control) }
    public var availableFeedback: Published? { decodedLastFeedback ? feedback : nil }
    public func precheck<Value>(_ property: KeyPath<TransformedProperty<T>, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\TransformedProperty<T>.control as AnyKeyPath), let proposed = value as? Published else { throw SBJProspectiveTransactionError.unsupportedValidation }
        guard sendControl != nil, prospectiveAvailability?(proposed) == true else {
            throw SBJValidationError(value, at: path, "Control availability has not been established.")
        }
    }
    @SBJExclude public var prospectiveAvailability: ((Published) -> Bool)?

	public typealias Published = T.Published
	public typealias Encoded = T.Encoded

	public nonisolated let id = UUID()
	private let sendControl: ((Encoded) -> Encoded?)?
	public let transformer: T
	public let defaultValue: Published
	@ObservationIgnored private var feedbackSubscription: DeviceSubscription?
	@ObservationIgnored private var decodedLastFeedback = false

	private static var controlNomenclature: SBJNomenclature { IoTNomenclature.iotControl }
	private static var feedbackNomenclature: SBJNomenclature { IoTNomenclature.iotFeedback }
	private static var feedbackOriginNomenclature: SBJNomenclature {
		.init(title: "Feedback origin", summary: "Distinguishes returned, received and unavailable feedback.")
	}
	private static var defaultValueNomenclature: SBJNomenclature { IoTNomenclature.iotDefaultValue }
	private static var encodedControlNomenclature: SBJNomenclature {
		.init(title: "Encoded request", summary: "Last encoded control request used for deduplication.")
	}
	private static var encodedFeedbackNomenclature: SBJNomenclature {
		.init(title: "Encoded feedback", summary: "Last incoming or returned encoded value, even if decoding fails.")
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

	private func issueControl(_ oldValue: Published) {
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
