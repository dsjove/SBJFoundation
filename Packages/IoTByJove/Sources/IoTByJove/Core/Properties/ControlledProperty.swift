//
//  ControlledProperty.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25
//

import Foundation
import Observation

@MainActor
public protocol ControlledProperty: Identifiable, AnyObject {
	associatedtype Published

	var id: UUID { get }
	var control: Published { get set }
	var feedback: Published { get }
	func reset()
}

@MainActor
@Observable
public final class LocalControlledProperty<Published>: ControlledProperty {
	public nonisolated let id = UUID()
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
	}

	public func issueControl(_ oldValue: Published) {
		guard let sendControl, oldValue != control else { return }
		let newEncodedControl = transformer.encode(control)
		guard encodedControl != newEncodedControl else { return }

		encodedControl = newEncodedControl
		if let autoFeedback = sendControl(newEncodedControl) {
			receiveFeedback(encodedValue: autoFeedback)
		}
	}

	public func receiveFeedback(encodedValue: Encoded?) {
		guard let encodedValue, encodedValue != encodedFeedback else { return }
		encodedFeedback = encodedValue

		guard let transformedFeedback = transformer.decode(encodedValue, previous: control) else { return }
		feedback = transformedFeedback

		if encodedControl == nil {
			encodedControl = encodedValue
			control = transformedFeedback
		}
	}
}
