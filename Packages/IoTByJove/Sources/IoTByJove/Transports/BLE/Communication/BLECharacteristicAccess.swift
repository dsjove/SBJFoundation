//
//  BLECharacteristicAccess.swift
//  IoTByJove
//
//  Created by David Giovannini on 7/4/21.
//

import Foundation
import SBJStructure

@SBJStructure
public enum BLEValueFailure: Equatable, Sendable {
	case rejected
	case missingValue
	case transport(domain: String, code: Int)
}

@SBJStructure
public enum BLEInitialRead: Equatable, Sendable {
	case ifEmpty
	case never
}

@SBJStructure
public enum BLENotificationState: Equatable, Sendable {
	@SBJStructure
	public enum Failure: Equatable, Sendable {
		case characteristicUnavailable
		case unsupported
		case rejected
		case unexpectedState
		case transport(domain: String, code: Int)
	}

	case inactive
	case enabling
	case active
	case disabling
	case failed(Failure)
}

/// Prefer this mode when both write types are available.
@SBJStructure
public enum BLEWriteMode: Hashable, Sendable {
	case withResponse
	case withoutResponse
}

/// Immediate admission only. Values arrive through the usual subscription.
@SBJStructure
public enum BLEReadRequestResult: Equatable, Sendable {
	case queued
	case disconnected
	case characteristicUnavailable
	case unsupported
	case rejected
}

@SBJStructure
public enum BLEWriteError: Error, Equatable, Sendable {
	case acknowledgementTimedOut
}

@SBJStructure(structuralEquivalence: false)
public enum BLEWriteResult: Sendable {
	@SBJStructure
	public enum NotSentReason: Equatable, Sendable {
		case disconnected
		case characteristicUnavailable
		case unsupported
		case payloadTooLarge(actual: Int, maximum: Int)
		case replaced
		case rejected
	}

	case notSent(NotSentReason)
	case sentOnly
	case responseReceived
	case error(Error)

	private static let notSentNomenclature = IoTNomenclature.iotBleNotSent
	private static let sentOnlyNomenclature = IoTNomenclature.iotBleSentOnly
	private static let responseReceivedNomenclature = IoTNomenclature.iotBleResponseReceived
	private static let errorNomenclature = IoTNomenclature.iotBleWriteError
}

/// UI-facing Bluetooth device access is main-actor isolated.
///
/// BLEClient forwards immutable events from its radio queue. The observable
/// cache, subscription callbacks and write completions belong to MainActor.
@MainActor
public protocol BLECharacteristicAccess: AnyObject {
	/// Whether the transport currently observes this endpoint as writable.
	func canWrite(_ address: DeviceAddress?) -> Bool
	/// A supplied callback receives the actual outcome regardless of mode.
	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	)
	@discardableResult
	func request(value: DeviceAddress) -> BLEReadRequestResult
	func cachedValue(for value: DeviceAddress) -> Data?
	func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription
}

public extension BLECharacteristicAccess {
	func canWrite(_ address: DeviceAddress?) -> Bool { false }

	func send(
		data: Data,
		to value: DeviceAddress,
		confirmed: (@MainActor (BLEWriteResult) -> Void)? = nil
	) {
		send(data: data, to: value, mode: .withoutResponse, confirmed: confirmed)
	}

	func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode
	) {
		send(data: data, to: value, mode: mode, confirmed: nil)
	}
}

@MainActor
public final class NullBLECharacteristicAccess: BLECharacteristicAccess {
	public init() {}

	public func send(
		data: Data,
		to value: DeviceAddress,
		mode: BLEWriteMode,
		confirmed: (@MainActor (BLEWriteResult) -> Void)?
	) {
		confirmed?(.notSent(.disconnected))
	}
	@discardableResult
	public func request(value: DeviceAddress) -> BLEReadRequestResult { .disconnected }
	public func cachedValue(for value: DeviceAddress) -> Data? { nil }
	public func sink(
		id: UUID,
		to characteristic: DeviceAddress,
		with: @escaping @MainActor (Data) -> Void
	) -> DeviceSubscription {
		DeviceSubscription {}
	}
}
