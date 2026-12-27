import Foundation
import IoTByJove
import IoTVendors
import SBJLocalization
import Observation
import SBJStructure

@SBJStructure
public struct PFOutput: Sendable {
	public let title: String
	public let role: PowerRole
	public let ports: [PFPort]
	public let inverted: Set<PFPort>

	public init(
		_ title: String,
		role: PowerRole,
		ports: [PFPort],
		inverted: Set<PFPort> = []
	) {
		self.title = title
		self.role = role
		self.ports = ports
		self.inverted = inverted
	}
}

/// The tag identifies a sighting within a roster. The installation survives reader changes.
@SBJStructure
public struct PFInstallation: PFMeta, Sendable {
	public enum Invalid: Error { case tag, channel, timeout, wiring, duplicate }
	public let installationID: UUID?
	public let id: Data
	public let name: String
	public var reportedName: String? { name }
	@SBJInteger(range: PFCommand.channelRange)
	public let channel: UInt8
	public let mode: PFMode
	@SBJNumber(min: 0)
	public let timeout: TimeInterval
	public let outputs: [PFOutput]

	public init(
		identity: UUID,
		tag: Data,
		name: String,
		channel: UInt8,
		mode: PFMode = .combo,
		timeout: TimeInterval = 0,
		outputs: [PFOutput]
	) throws {
		guard tag.contains(where: { $0 != 0 }) else { throw Invalid.tag }
		guard PFCommand.channelRange.contains(Int(channel)) else { throw Invalid.channel }
		guard timeout.isFinite, timeout >= 0 else { throw Invalid.timeout }
		var used = Set<PFPort>()
		for output in outputs {
			guard !output.ports.isEmpty, output.role.calibrated(0) != nil,
				output.inverted.isSubset(of: Set(output.ports)),
				output.role != .lighting || output.inverted.isEmpty else { throw Invalid.wiring }
			for port in output.ports where !used.insert(port).inserted { throw Invalid.wiring }
		}
		installationID = identity
		id = tag
		self.name = name
		self.channel = channel
		self.mode = mode
		self.timeout = timeout
		self.outputs = outputs
	}
}

@SBJStructure
public enum PFSubmission: Sendable, Equatable { case submitted, interrupted }

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false, hasContent: false)
public final class PowerFunctionsFacility: StoppableFacility, FacilityOperationalReporting, FacilityStatusProviding {
	public let id: UUID
	public let names: DeviceNames
	public var connectionState: ConnectionState { connection.state }
	private static var connectionStateNomenclature: SBJNomenclature {
		.init(title: "Connection state", summary: "Current observed connection state, not a connection request.")
	}
	public var canOperate: Bool { connectionState == .connected }
	private static var canOperateNomenclature: SBJNomenclature {
		.init(title: "Can operate", summary: "Connection readiness; individual controls may have additional availability requirements.")
	}
	public var name: String { names.displayName }
	@SBJExclude public var icon: FacilityIcon { .powerFunctions }
	@SBJExclude public let connection: FacilityConnection
	public private(set) var outputs: [PowerChannel<PFSubmission>] = []
	private var removed = false

	public init(device: PFDevice<PFInstallation>) {
		id = device.id
		names = device.names
		connection = FacilityConnection(observing: { device.pfConnectionState })
		outputs = device.info.outputs.map { output in
			PowerChannel<PFSubmission>(
				nomenclature: .init(title: output.title),
				role: output.role,
				available: { [weak self] in self?.removed == false && device.pfConnectionState == .connected }
			) { [weak self] percent, complete in
				let power = Int8((percent * 127 / 100).rounded())
				for port in output.ports {
					guard self?.removed == false, device.pfConnectionState == .connected else {
						complete(.interrupted)
						return
					}
					device.transmit(port: port, power: output.inverted.contains(port) ? -power : power)
				}
				complete(.submitted)
			}
		}
	}

	@SBJExclude public var deviceStatus: DeviceStatus {
		var status = DeviceStatus()
		status.service = "Power Functions"
		status.setNames(names)
		status.connection = connection.state.presentedValue
		return status
	}

	@SBJExclude public var operationalStatus: FacilityOperationalStatus {
		.init(
			revisions: outputs.map(\.requestRevision),
			outputs: outputs.map { OutputStatus($0) },
			canStop: outputs.allSatisfy { $0.isAvailable }
		)
	}

	@SBJExclude
	public func fullStop() {
		for output in outputs { output.request(0) }
	}

	@SBJExclude
	public func didRemove() {
		guard !removed else { return }
		fullStop()
		removed = true
		for output in outputs { output.reset() }
	}
}

public extension FacilityRepository {
	/// Use one roster per transmitter and tag namespace. Subscribe readers to the returned scanner.
	@discardableResult
	func addPowerFunctions(
		transmitter: any PFTransmitter,
		installations: [PFInstallation],
		presentFacilities: Bool = true
	) throws -> PFClient<PFInstallation> {
		var tags: [Data: PFInstallation] = [:]
		var identities = Set<UUID>()
		var routes: [UInt8: Set<PFPort>] = [:]
		for installation in installations {
			for port in installation.outputs.flatMap(\.ports) {
				guard routes[installation.channel, default: []].insert(port).inserted else {
					throw PFInstallation.Invalid.duplicate
				}
			}
			guard let identity = installation.installationID, identities.insert(identity).inserted,
				tags.updateValue(installation, forKey: installation.id) == nil else {
				throw PFInstallation.Invalid.duplicate
			}
		}
		let scanner = PFClient<PFInstallation>(transmitter: transmitter) { [tags] sample in
			tags[sample.rfid.id]
		}
		addScanner(scanner, presentFacilities: presentFacilities) { [PowerFunctionsFacility(device: $0)] }
		return scanner
	}
}

extension PFSubmission: DeliveryDescribing {
	public var deliveryDescription: String {
		switch self {
		case .submitted: "Submitted to transmitter"
		case .interrupted: "Transmission interrupted"
		}
	}
}
