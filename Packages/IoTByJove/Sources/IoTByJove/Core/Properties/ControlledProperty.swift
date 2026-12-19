//
//  ControlledProperty.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25
//

import Foundation
import Observation

@MainActor
public protocol ControlRequesting: Identifiable, AnyObject {
	associatedtype Published

	var id: UUID { get }
	var control: Published { get set }
}

public enum FeedbackOrigin: Sendable, Equatable {
	case unavailable
	case local
	case returned
	case received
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
public final class LocalControlledProperty<Published>: ControlledProperty {
	public nonisolated let id = UUID()
	public var feedbackOrigin: FeedbackOrigin { .local }
	private let defaultValue: Published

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
public class TransformedProperty<T: ValueTransforming>: ControlledProperty {
	public typealias Published = T.Published
	public typealias Encoded = T.Encoded

	public nonisolated let id = UUID()
	public let sendControl: ((Encoded) -> Encoded?)?
	public let transformer: T
	public let defaultValue: Published

	@ObservationIgnored private var decodedLastFeedback = false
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
