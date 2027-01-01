import Foundation
import IoTByJove
import Observation
import SBJLocalization
import SBJStructure

@MainActor
@Observable
@SBJStructure(structuralEquivalence: false)
public final class ArduinoDisplay: @MainActor SBJStructuralPropertyOverlay, @MainActor SBJProspectiveInvariantCheckable {
	public static var propertyOverlay: SBJPropertyOverlay<ArduinoDisplay> {
		.init(read: \.feedback, write: \.control)
	}

	public let frame: JoveRegister<ArduinoR4Matrix>
	public let liveAddress = DeviceAddress(component: JoveComponent.display, category: JoveCategory.power,
		subCategory: EmptySubCategory(1), channel: PropertyChannel.control)
	public var canSendLive: Bool { active && device?.canWrite(liveAddress) == true }
	@ObservationIgnored private weak var device: (any BLECharacteristicAccess)?
	private var active = true
	@ObservationIgnored private var busy = false
	@ObservationIgnored private var cooldown: Task<Void, Never>?
	private struct Pending {
		let value: ArduinoR4Matrix
		let live: Bool
		let allowed: @MainActor () -> Bool
		let completion: @MainActor (BLEWriteResult) -> Void
	}
	@ObservationIgnored private var pending: Pending?
	private static let liveAddressNomenclature = SBJNomenclature(title: "Live display endpoint", summary: "Direct frame update without a transition.")
	private static let canSendLiveNomenclature = SBJNomenclature(title: "Live drawing available", summary: "The current device exposes a direct frame endpoint.")
	public var hasContent: Bool { frame.hasContent }

	public static let nomenclature = SBJNomenclature(
		title: "Display",
		summary: "12 by 8 monochrome LED display.",
		aliases: ["LED display", "screen", "LED matrix"]
	)
	private static let frameNomenclature = SBJNomenclature(title: "LED matrix frame", summary: "Register containing the reported frame and transport addresses.")
	private static let feedbackNomenclature = SBJNomenclature(title: "Displayed image", summary: "Last reported LED image; absent until received.")
	private static let controlNomenclature = SBJNomenclature(title: "Display image", summary: "Requested LED image. Sending a frame does not confirm display feedback.")
	private static let requestedNomenclature = SBJNomenclature(title: "Requested image", summary: "Last requested frame, not observed feedback.")
	private static let deliveryNomenclature = SBJNomenclature(title: "Frame delivery", summary: "Last transport outcome, not confirmation of the displayed image.")

	public private(set) var requested: ArduinoR4Matrix?
	public private(set) var delivery: BLEWriteResult?
	@ObservationIgnored private var requestRevision: UInt64 = 0

	@SBJFieldPresentation(excludeFrom: .editor)
	public var feedback: ArduinoR4Matrix? { frame.reported }

	@SBJFieldPresentation(excludeFrom: .editor)
	public var control: ArduinoR4Matrix {
		get { requested ?? feedback ?? ArduinoR4Matrix() }
		set {
			guard frame.canSend else { return }
			request(newValue) { _ in }
		}
	}

	public func precheck<Value>(
		_ property: KeyPath<ArduinoDisplay, Value>,
		setting value: Value,
		at path: SBJValidationKeyPath
	) throws {
		guard (property as AnyKeyPath) == (\ArduinoDisplay.control as AnyKeyPath),
			  value is ArduinoR4Matrix else { throw SBJProspectiveTransactionError.unsupportedValidation }
		guard frame.canSend else {
			throw SBJValidationError(value, at: path, "Display write endpoint unavailable.")
		}
	}

	/// Both manual and prospective assignment use the existing register send.
	/// Do not update reported feedback or treat transport delivery as feedback.
	@SBJExclude
	public func request(_ value: ArduinoR4Matrix, allowed: @escaping @MainActor () -> Bool = { true }, completion: @escaping @MainActor (BLEWriteResult) -> Void) {
		enqueue(.init(value: value, live: false, allowed: allowed, completion: completion))
	}

	/// Coalesce only waiting frames. At most one BLE write is outstanding and
	/// direct frames are paced to at most 20 per second, without a task per pixel.
	@SBJExclude
	public func requestLive(
		_ value: ArduinoR4Matrix,
		allowed: @escaping @MainActor () -> Bool = { true },
		completion: @escaping @MainActor (BLEWriteResult) -> Void = { _ in }
	) {
		guard pending?.live != false, canSendLive, allowed() else { completion(.notSent(.unsupported)); return }
		enqueue(.init(value: value, live: true, allowed: allowed, completion: completion))
	}

	private func enqueue(_ command: Pending) {
		guard active else { command.completion(.notSent(.disconnected)); return }
		let previous = pending
		pending = command
		previous?.completion(.notSent(.replaced))
		drain()
	}

	private func drain() {
		guard active, !busy, let command = pending else { return }
		pending = nil
		guard command.allowed(), !command.live || canSendLive else {
			command.completion(.notSent(.rejected))
			drain()
			return
		}
		busy = true
		requestRevision &+= 1
		let revision = requestRevision
		requested = command.value
		delivery = nil
		let finish: @MainActor (BLEWriteResult) -> Void = { [weak self] result in
			guard let self, self.active, revision == self.requestRevision else {
				command.completion(.notSent(.disconnected))
				return
			}
			self.delivery = result
			command.completion(result)
			guard self.active, revision == self.requestRevision else { return }
			if command.live {
				self.cooldown = Task { @MainActor [weak self] in
					do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
					guard let self, self.active else { return }
					self.cooldown = nil
					self.busy = false
					self.drain()
				}
			} else {
				self.busy = false
				self.drain()
			}
		}
		if command.live {
			guard let device else { finish(.notSent(.disconnected)); return }
			device.send(data: command.value.pack(), to: liveAddress, mode: .withResponse, confirmed: finish)
		} else {
			frame.send(command.value, mode: .withResponse, completion: finish)
		}
	}

	@SBJExclude
	public func cancelPendingLive() {
		guard let command = pending, command.live else { return }
		pending = nil
		command.completion(.notSent(.replaced))
	}

	/// Retire requests on service loss, even when the same component will
	/// survive service rediscovery. Late transport completions cannot drain it.
	@SBJExclude
	public func resetRequests() {
		requestRevision &+= 1
		cooldown?.cancel()
		cooldown = nil
		busy = false
		let command = pending
		pending = nil
		command?.completion(.notSent(.disconnected))
	}

	@SBJExclude
	public func invalidate() {
		active = false
		resetRequests()
		frame.invalidate()
	}

	public init(device: any BLECharacteristicAccess) {
		self.device = device
		let address = DeviceAddress(component: JoveComponent.display, category: JoveCategory.power)
		if let peripheral = device as? BLEDevice {
			peripheral.registerCharacteristicNomenclature(Self.frameNomenclature, for: address)
			peripheral.registerCharacteristicNomenclature(Self.liveAddressNomenclature, for: liveAddress)
		}
		frame = .init(device: device, feedback: address, control: address)
	}
}
