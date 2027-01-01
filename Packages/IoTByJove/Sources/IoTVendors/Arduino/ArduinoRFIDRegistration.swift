import Foundation
import IoTByJove
import Observation
import SBJLocalization

/// One application-defined tag and its logical LED image. RFID length is identity.
public struct ArduinoRFIDRegistration: Equatable, Sendable {
	public let tag: Data
	public let logo: ArduinoR4Matrix

	public init(tag: Data, logo: ArduinoR4Matrix) {
		self.tag = tag
		self.logo = logo
	}
}

/// Complete durable station configuration, including its own idle image.
public struct ArduinoRFIDTable: Equatable, Sendable {
	public let entries: [ArduinoRFIDRegistration]
	public let idleLogo: ArduinoR4Matrix?

	public init(entries: [ArduinoRFIDRegistration], idleLogo: ArduinoR4Matrix? = nil) {
		self.entries = entries.sorted { $0.tag.lexicographicallyPrecedes($1.tag) }
		self.idleLogo = idleLogo
	}
}

/// The Train Station registration protocol. The app replaces the entire snapshot;
/// an empty snapshot removes all registrations. No packet exceeds 20 bytes.
public enum ArduinoRFIDRegistryProtocol {
	public static let capacity = 32
	public static var command: DeviceAddress {
		DeviceAddress(component: JoveComponent.system, category: JoveCategory.address,
			subCategory: EmptySubCategory(1), channel: PropertyChannel.control)
	}
	public static var status: DeviceAddress { command.apply(channel: PropertyChannel.feedback) }

	public enum ValidationError: Error { case capacity, invalidTag, duplicateTag }

	public static func packets(_ entries: [ArduinoRFIDRegistration], token: UInt32, idleLogo: ArduinoR4Matrix? = nil) throws -> [Data] {
		guard entries.count <= capacity else { throw ValidationError.capacity }
		guard entries.allSatisfy({ [4, 7, 10].contains($0.tag.count) && $0.tag.contains(where: { $0 != 0 }) })
		else { throw ValidationError.invalidTag }
		guard Set(entries.map(\.tag)).count == entries.count else { throw ValidationError.duplicateTag }
		var begin = Data([0])
		token.pack(into: &begin)
		begin.append(UInt8(entries.count))
		var result = [begin]
		for (index, entry) in entries.enumerated() {
			var tag = Data([1, UInt8(index), UInt8(entry.tag.count)])
			tag.append(entry.tag)
			result.append(tag)
			var logo = Data([2, UInt8(index)])
			logo.append(entry.logo.pack())
			result.append(logo)
		}
		if let idleLogo {
			var idle = Data([4])
			idle.append(idleLogo.pack())
			result.append(idle)
		}
		var commit = Data([3])
		token.pack(into: &commit)
		result.append(commit)
		return result
	}

	static func decodeStatus(_ bytes: Data) -> (UInt32, UInt8)? {
		guard bytes.count == 5 else { return nil }
		var cursor = 0
		guard let token = try? UInt32(unpack: bytes, &cursor) else { return nil }
		return (token, bytes[4])
	}
}

/// One lifecycle-scoped synchronizer; no writes on construction. Transport ACKs
/// pace packets, and a token-correlated firmware status establishes persistent storage.
@MainActor
@Observable
public final class ArduinoRFIDRegistry {
	public enum Status: Equatable {
		case disconnected, unsupported, synchronizing, saved, invalidRegistration, storageError, unverified
		public var text: String {
			switch self {
			case .disconnected: "Registration not connected"
			case .unsupported: "Station firmware does not support registration"
			case .synchronizing: "Saving RFID registrations…"
			case .saved: "RFID registrations saved on station"
			case .invalidRegistration: "Invalid RFID registration (maximum 32 unique tags)"
			case .storageError: "Station could not save registrations to persistent memory"
			case .unverified: "Station registration not verified; retry"
			}
		}
	}

	public private(set) var status: Status = .disconnected
	/// Diagnostic stage of the current or failed transfer (not another command path).
	public private(set) var detail: String?
	@ObservationIgnored private weak var device: (any BLECharacteristicAccess)?
	@ObservationIgnored private var subscription: DeviceSubscription?
	@ObservationIgnored private var task: Task<Void, Never>?
	@ObservationIgnored private var desired = ArduinoRFIDTable(entries: [])
	private var confirmed: ArduinoRFIDTable?
	/// Count of the table acknowledged as saved by this connection, not the
	/// number of RFID records that happen to be in the app.
	public var confirmedTagCount: Int? { confirmed?.entries.count }
	@ObservationIgnored private var received: (UInt32, UInt8)?
	@ObservationIgnored private var generation: UInt64 = 0
	@ObservationIgnored private var ready = false
	@ObservationIgnored private var active = true

	public init(device: any BLECharacteristicAccess) {
		self.device = device
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(.init(title: "RFID table setup"), for: ArduinoRFIDRegistryProtocol.command)
			peripheral.registerCharacteristicNomenclature(.init(title: "RFID table persistence status"), for: ArduinoRFIDRegistryProtocol.status)
		}
		subscription = device.sink(id: UUID(), to: ArduinoRFIDRegistryProtocol.status) { [weak self] data in
			if let value = ArduinoRFIDRegistryProtocol.decodeStatus(data) { self?.received = value }
		}
	}

	/// Called by the device lifecycle after discovery; called with false on loss.
	public func setReady(_ ready: Bool) {
		guard active else { return }
		if self.ready == ready { return }
		self.ready = ready
		generation &+= 1
		task?.cancel()
		task = nil
		confirmed = nil
		received = nil
		if ready { start() } else {
			status = .disconnected
			detail = nil
		}
	}

	public func replace(with entries: [ArduinoRFIDRegistration], idleLogo: ArduinoR4Matrix? = nil) {
		desired = ArduinoRFIDTable(entries: entries, idleLogo: idleLogo)
		if ready { start() }
	}

	public func retry() {
		guard active, ready, task == nil else { return }
		confirmed = nil
		start()
	}

	private func trace(_ message: String) {
		#if DEBUG
		print("[RFID registry] \(message)")
		#endif
	}

	public func invalidate() {
		setReady(false)
		active = false
		subscription?.cancel()
		subscription = nil
	}

	private func start() {
		guard active, ready, task == nil, confirmed != desired else { return }
		guard device?.canWrite(ArduinoRFIDRegistryProtocol.command) == true else {
			status = .unsupported
			detail = "Registry command characteristic 01000101 is not writable"
			trace(detail ?? "")
			return
		}
		let entries = desired
		let token = UInt32.random(in: 1...UInt32.max)
		guard let packets = try? ArduinoRFIDRegistryProtocol.packets(entries.entries, token: token, idleLogo: entries.idleLogo) else {
			status = .invalidRegistration
			detail = "Installation table cannot be encoded for this station"
			trace(detail ?? "")
			return
		}
		let current = generation
		received = nil
		confirmed = nil
		status = .synchronizing
		detail = "Sending \(entries.entries.count) tags (\(packets.count) packets)"
		trace("Begin token \(token), \(entries.entries.count) tags, \(packets.count) packets")
		task = Task { @MainActor [weak self] in
			guard let self else { return }
			let result = await self.transfer(packets, token: token, generation: current)
			guard self.active, self.generation == current, !Task.isCancelled else { return }
			self.task = nil
			self.status = result
			if result == .saved {
				self.confirmed = entries
				self.detail = nil
			}
			self.trace("Token \(token): \(result.text)")
			// Only a new desired snapshot causes a follow-up; no endless retries.
			if self.desired != entries { self.start() }
		}
	}

	private func transfer(_ packets: [Data], token: UInt32, generation: UInt64) async -> Status {
		for (index, packet) in packets.enumerated() {
			guard active, ready, self.generation == generation, !Task.isCancelled, let device else { return .disconnected }
			let result: BLEWriteResult = await withCheckedContinuation { continuation in
				device.send(data: packet, to: ArduinoRFIDRegistryProtocol.command, mode: .withResponse) {
					continuation.resume(returning: $0)
				}
			}
			guard active, ready, self.generation == generation, !Task.isCancelled else { return .disconnected }
			guard case .responseReceived = result else {
				detail = "Packet \(index + 1)/\(packets.count): \(String(describing: result))"
				trace(detail ?? "")
				return .unverified
			}
			trace("Token \(token), packet \(index + 1)/\(packets.count), opcode \(packet.first ?? 255): acknowledged")
		}
		detail = "All packets delivered; waiting for station storage confirmation"
		trace(detail ?? "")
		// The ATT response confirms delivery, not processing or disk persistence.
		// Read back in case the notification subscription was not yet active.
		for _ in 0..<30 {
			guard active, ready, self.generation == generation, !Task.isCancelled else { return .disconnected }
			if let (observedToken, code) = received, observedToken == token {
				switch code {
				case 1: return .saved
				case 2:
					detail = "Station rejected the received table"
					return .invalidRegistration
				case 3:
					detail = "Station accepted the table but persistent storage failed. Check Arduino serial (r)."
					return .storageError
				default: break
				}
			}
			_ = device?.request(value: ArduinoRFIDRegistryProtocol.status)
			do { try await Task.sleep(for: .milliseconds(200)) } catch { return .disconnected }
		}
		detail = "All packets delivered; no matching storage confirmation"
		return .unverified
	}
}
