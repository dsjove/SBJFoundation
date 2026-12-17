//
//  BLEProperty.swift
//  IoTByJove
//
//  Created by David Giovannini on 3/24/25
//

import Foundation

@MainActor
public class BLEProperty<T: ValueTransforming>: TransformedProperty<T>
where T.Encoded: IoTSerializable {
	private var sink: DeviceSubscription?

	public init(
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

		super.init(
			sendControl: sendControl,
			transformer: transformer,
			defaultValue: defaultValue
		)

		if let data = broadcaster.cachedValue(for: feedbackChar), !data.isEmpty {
			receiveFeedback(encodedValue: try? Encoded(unpack: data))
		}

		sink = broadcaster.sink(id: id, to: feedbackChar) { [weak self] data in
			self?.receiveFeedback(encodedValue: try? Encoded(unpack: data))
		}
	}

	public convenience init(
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
