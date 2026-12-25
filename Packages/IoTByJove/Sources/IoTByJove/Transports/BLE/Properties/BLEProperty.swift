//
//  BLEProperty.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25
//

import Foundation

/// A transformed control configured with a Bluetooth feedback subscription.
public typealias BLEProperty<T: ValueTransforming> = TransformedProperty<T> where T.Encoded: IoTSerializable

@MainActor
public extension TransformedProperty where T.Encoded: IoTSerializable {

	convenience init(
		broadcaster: any BLECharacteristicAccess,
		controlChar: DeviceAddress,
		feedbackChar: DeviceAddress,
		transformer: T,
		defaultValue: Published
	) {
		let sendControl: ((Encoded) -> Encoded?)? = {
			broadcaster.send(data: $0.pack(), to: controlChar)
			return nil
		}

		self.init(
			sendControl: sendControl,
			transformer: transformer,
			defaultValue: defaultValue
		)

        prospectiveAvailability = { [weak broadcaster] _ in
            (broadcaster as? BLEDevice)?.canWrite(controlChar) == true
        }

		if let data = broadcaster.cachedValue(for: feedbackChar), !data.isEmpty {
			receiveFeedback(encodedValue: try? Encoded(unpack: data))
		}

		retainFeedbackSubscription(broadcaster.sink(id: id, to: feedbackChar) { [weak self] data in
			self?.receiveFeedback(encodedValue: try? Encoded(unpack: data))
		})
	}

	convenience init(
		broadcaster: any BLECharacteristicAccess,
		characteristic: DeviceAddress,
		transformer: T,
		defaultValue: Published
	) {
		self.init(
			broadcaster: broadcaster,
			controlChar: characteristic,
			feedbackChar: characteristic,
			transformer: transformer,
			defaultValue: defaultValue
		)
	}
}
