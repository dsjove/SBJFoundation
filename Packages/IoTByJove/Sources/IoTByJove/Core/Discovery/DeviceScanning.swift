//
//  DeviceScanning.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/18/26.
//

import Foundation

/// A nil failure denotes the initial state or an intentional disconnect.
public enum ConnectionState: Hashable, Sendable {
	case disconnected(ConnectionError? = nil)
	case connecting(ConnectionProgress = .initiating)
	case connected

	public var isDisconnected: Bool {
		if case .disconnected = self { return true }
		return false
	}
}

/// Transports may skip phases. Progress conveys no additional readiness requirements.
public enum ConnectionProgress: String, Hashable, Sendable {
	case initiating
	case establishing
	case discovering
	case configuring
}

/// A transport-independent reason and a value snapshot of the underlying error.
public struct ConnectionError: LocalizedError, Hashable, Sendable {
	public enum Reason: String, Hashable, Sendable {
		case unavailable
		case permissionDenied
		case deviceUnavailable
		case timedOut
		case connectionFailed
		case incompatibleDevice
		case discoveryFailed
		case connectionLost
	}

	public let reason: Reason
	public let progress: ConnectionProgress?
	public let domain: String?
	public let code: Int?
	public let diagnostic: String?

	public init(
		_ reason: Reason,
		progress: ConnectionProgress? = nil,
		underlying: (any Error)? = nil
	) {
		self.reason = reason
		self.progress = progress
		let source = underlying.map { $0 as NSError }
		domain = source?.domain
		code = source?.code
		diagnostic = source?.localizedDescription
	}

	public var errorDescription: String? { presentedValue }
}

public protocol DeviceIdentifiable: Identifiable {
	var id: UUID { get }
	/// The immutable identity reference is nonisolated; its contents remain main-actor isolated.
	var names: DeviceNames { get }
}

@MainActor
public protocol DeviceScanning: AnyObject {
	var scanning: Bool { get set }
}

@MainActor
public protocol DeviceScanner: DeviceScanning {
	associatedtype Device: DeviceIdentifiable
	var devices: [Device] { get }
}
