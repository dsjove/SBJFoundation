import IoTByJove
import IoTVendors
import SBJLocalization
import SBJStructure

/// The interpreted state of a docking sensor, independent of its wire encoding.
@SBJStructure
public enum DockingState: UInt8, Sendable {
	case none = 0, passive, charging
}

/// Read-only feedback. A missing or unrecognized value is unknown, not undocked.
@MainActor
@SBJStructure(structuralEquivalence: false)
public struct DockingFeedback {
	private let register: JoveRegister<UInt8>
	private let decode: @MainActor (UInt8) -> DockingState?

	public var state: DockingState? {
		guard let code = register.reported else { return nil }
		return decode(code)
	}
	public var reportedCode: UInt8? { register.reported }

	public static let stateNomenclature = SBJNomenclature(title: "Docking state", summary: "Reported docking state; an absent or unrecognized code is unknown.")
	public static let reportedCodeNomenclature = #SBJAutoNomenclature(summary: "Raw reported docking code.")

	init(register: JoveRegister<UInt8>, decode: @escaping @MainActor (UInt8) -> DockingState?) {
		self.register = register
		self.decode = decode
	}
}
