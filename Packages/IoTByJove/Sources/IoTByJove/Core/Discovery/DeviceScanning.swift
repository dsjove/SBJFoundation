//
//  DeviceScanning.swift
//  IoTByJove
//
//  Created by David Giovannini on 1/18/26.
//

import Foundation
import SBJStructure
import SBJLocalization

/// A nil failure denotes the initial state or an intentional disconnect.
@SBJStructure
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
@SBJStructure
public enum ConnectionProgress: String, Hashable, Sendable {
	case initiating
	case establishing
	case discovering
	case configuring
}

/// A transport-independent reason and a value snapshot of the underlying error.
@SBJStructure
public struct ConnectionError: LocalizedError, Hashable, Sendable {
	@SBJStructure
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
	@SBJFieldPresentation(exclude: true)
	public let diagnostic: String?

	public static let reasonNomenclature = IoTNomenclature.iotLinkReason
	public static let progressNomenclature = IoTNomenclature.iotLinkProgress
	public static let domainNomenclature = #SBJAutoNomenclature(summary: "Underlying error domain, when supplied.")
	public static let codeNomenclature = #SBJAutoNomenclature(summary: "Underlying error code, when supplied.")
	public static let diagnosticNomenclature = #SBJAutoNomenclature(summary: "Underlying diagnostic text; not the user-facing connection status.")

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

	@SBJExclude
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
