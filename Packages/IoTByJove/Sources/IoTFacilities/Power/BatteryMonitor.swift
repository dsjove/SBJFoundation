import Observation
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class BatteryMonitor {
	@SBJStructure
	public enum State: Equatable, Sendable {
		case unknown
		case reading
		case voltage(Double)
		case unavailable
	}

	public private(set) var state: State = .unknown
	public private(set) var successfulReads: UInt64 = 0
	public private(set) var lastVoltage: Double?
	/// A reported voltage, including zero, is an observation.
	public var hasContent: Bool { lastVoltage != nil }
	private let read: @MainActor () async -> Double?
	@ObservationIgnored private var generation: UInt64 = 0

	public init(readVolts: @escaping @MainActor () async -> Double?) {
		read = readVolts
	}

	@SBJExclude
	public func refresh() async {
		guard state != .reading, !Task.isCancelled else { return }
		let current = generation
		state = .reading
		let volts = await read()
		guard current == generation else { return }
		if Task.isCancelled {
			state = .unknown
		} else if let volts, volts.isFinite, volts >= 0 {
			lastVoltage = volts
			state = .voltage(volts)
			successfulReads &+= 1
		} else {
			lastVoltage = nil
			state = .unavailable
		}
	}

	@SBJExclude
	public func reset() {
		generation &+= 1
		state = .unknown
		successfulReads = 0
		lastVoltage = nil
	}
}
