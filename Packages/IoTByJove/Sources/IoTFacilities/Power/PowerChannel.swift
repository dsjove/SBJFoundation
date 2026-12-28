import Foundation
import Observation
import IoTByJove
import SBJLocalization
import SBJStructure

/// The idle threshold is inclusive on the moving side, in percent.
@SBJStructure
public enum PowerRole: Equatable, Sendable {
	case motor(idlePercent: Double)
	case lighting

	// These cases classify an output's control behavior; they are not the
	// logical names of the installed outputs themselves.
	private static let motorNomenclature = SBJNomenclature(
		title: "Motor role", summary: "Signed power with an idle threshold."
	)
	private static let lightingNomenclature = SBJNomenclature(
		title: "Lighting role", summary: "Nonnegative brightness from zero to 100 percent."
	)

	public var range: ClosedRange<Double> {
		switch self {
		case .motor: -100...100
		case .lighting: 0...100
		}
	}

	public var idlePercent: Double {
		switch self {
		case .motor(let idle): idle
		case .lighting: 0
		}
	}

	public func calibrated(_ request: Double) -> Double? {
		guard request.isFinite, (0...100).contains(idlePercent) else { return nil }
		let bounded = request.clamped(to: range)
		return abs(bounded) < idlePercent ? 0 : bounded
	}
}

public enum ControlDelivery<Outcome> {
	case idle
	case pending
	case completed(Outcome)
}

extension ControlDelivery: Equatable where Outcome: Equatable {}
extension ControlDelivery: Sendable where Outcome: Sendable {}

/// One logical output. Never infer a physical reading from a write completion.
@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class PowerChannel<Outcome>: ControlRequesting, @MainActor SBJProspectiveInvariantCheckable, @MainActor SBJStructuralPropertyOverlay {
    public static var propertyOverlay: SBJPropertyOverlay<PowerChannel<Outcome>> {
        .init(read: \.feedback, write: \.control)
    }

    public func precheck<Value>(_ property: KeyPath<PowerChannel<Outcome>, Value>, setting value: Value, at path: SBJValidationKeyPath) throws {
        guard (property as AnyKeyPath) == (\PowerChannel<Outcome>.control as AnyKeyPath), let percent = value as? Double else {
            throw SBJProspectiveTransactionError.unsupportedValidation
        }
        guard isAvailable, percent.isFinite, role.range.contains(percent), role.calibrated(percent) != nil else {
            throw SBJValidationError(value, at: path, "Power unavailable or outside the permitted range.")
        }
    }

	public typealias Published = Double
	public typealias Completion = @MainActor (Outcome) -> Void
	public typealias Send = @MainActor (Double, @escaping Completion) -> Void

	public nonisolated let id = UUID()
	public let nomenclature: SBJNomenclature
	public var name: String { nomenclature.title }
	public private(set) var role: PowerRole
	public let allowsCalibration: Bool
	public private(set) var delivery: ControlDelivery<Outcome> = .idle
	@SBJNumber(range: -100...100)
	public private(set) var requested = 0.0
	private let available: @MainActor () -> Bool
	private let read: @MainActor () -> Double?
	private let send: Send
	public private(set) var requestRevision: UInt64 = 0
	@ObservationIgnored private var command: UInt64 = 0

	public init(
		nomenclature: SBJNomenclature,
		role: PowerRole,
		allowsCalibration: Bool = false,
		available: @escaping @MainActor () -> Bool,
		feedback: @escaping @MainActor () -> Double? = { nil },
		send: @escaping Send
	) {
		self.nomenclature = nomenclature
		self.role = role
		self.allowsCalibration = allowsCalibration && role != .lighting
		self.available = available
		self.read = feedback
		self.send = send
	}

	public var isAvailable: Bool { available() }
	@SBJFieldPresentation(excludeFrom: .editor)
	public var feedback: Double? { read() }

	private static var isAvailableNomenclature: SBJNomenclature {
		.init(title: "Available", summary: "Whether the output currently accepts power requests.")
	}

	private static var requestedNomenclature: SBJNomenclature {
		OutputStatus.requestedPercentNomenclature
	}

	private static var feedbackNomenclature: SBJNomenclature {
		OutputStatus.measuredPercentNomenclature
	}

	private static var deliveryNomenclature: SBJNomenclature {
		.init(title: "Command delivery", summary: "Transport result, not confirmation of a physical effect.")
	}
	private static var controlNomenclature: SBJNomenclature {
		.init(title: "Power", summary: "Requested power in percent. Motor range is -100 to 100; lighting range is 0 to 100. Not measured feedback.")
	}
	@SBJFieldPresentation(excludeFrom: .editor)
	@SBJNumber(range: -100...100)
	public var control: Double {
		get { requested }
		set { request(newValue) }
	}



	/// A repeated zero is intentional. The transport replaces queued work by key.
	@discardableResult
	@SBJExclude
	public func request(_ percent: Double) -> Bool {
		guard isAvailable, let output = role.calibrated(percent) else { return false }
		requestRevision &+= 1
		command &+= 1
		let current = command
		requested = percent.clamped(to: role.range)
		delivery = .pending
		send(output) { [weak self] outcome in
			guard let self, self.command == current else { return }
			self.delivery = .completed(outcome)
		}
		return true
	}

	/// Reapply the current nonzero request when its idle threshold changes.
	/// Lowering the threshold can immediately energize the motor.
	@discardableResult
	@SBJExclude
	public func setIdlePercent(_ percent: Double) -> Bool {
		guard allowsCalibration, isAvailable, percent.isFinite,
			(0...100).contains(percent) else { return false }
		if role.idlePercent != percent {
			role = .motor(idlePercent: percent)
			if requested != 0 {
				return request(requested)
			}
			requestRevision &+= 1
		}
		return true
	}

	/// Forget session state without issuing a physical command.
	@SBJExclude
	public func reset() {
		command &+= 1
		requestRevision &+= 1
		requested = 0
		delivery = .idle
	}
}
