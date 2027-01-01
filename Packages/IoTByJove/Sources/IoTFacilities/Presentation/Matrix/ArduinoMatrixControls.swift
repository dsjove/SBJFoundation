import IoTByJove
import IoTVendors
import SwiftUI

/// Live, read-only feedback. Unknown is distinct from a reported blank frame.
@MainActor
public struct ArduinoDisplayView: View {
	private let display: ArduinoDisplay

	public init(display: ArduinoDisplay) {
		self.display = display
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Text("Display").font(.headline)
			let frame = display.frame.reported ?? .init()
			ArduinoMatrixView(frame: frame)
		}
	}
}

/// Embedded device editor. Only an unacknowledged or local draft masks reported feedback.
@MainActor
public struct ArduinoMatrixControls: View {
	private let display: ArduinoDisplay
	private let canWrite: @MainActor () -> Bool
	private let canWriteLive: @MainActor () -> Bool
	private let didApply: (ArduinoR4Matrix) -> Void
	@State private var draft: ArduinoR4Matrix?
	@State private var applying = false

	public init(display: ArduinoDisplay, canWrite: @escaping @MainActor () -> Bool = { true },
		canWriteLive: (@MainActor () -> Bool)? = nil, didApply: @escaping (ArduinoR4Matrix) -> Void = { _ in }) {
		self.display = display
		self.canWrite = canWrite
		self.canWriteLive = canWriteLive ?? { canWrite() && display.canSendLive }
		self.didApply = didApply
	}

	/// Explicitly select another device for a multi-peripheral facility.
	public init(
		display: ArduinoDisplay,
		context: FacilityViewContext,
		device: BLEDevice? = nil,
		didApply: @escaping (ArduinoR4Matrix) -> Void = { _ in }
	) {
		self.init(display: display,
			canWrite: { context.canWrite(display.frame.controlAddress, on: device) },
			canWriteLive: { context.canWrite(display.liveAddress, on: device) },
			didApply: didApply)
	}

	private var workingFrame: ArduinoR4Matrix {
		draft ?? display.frame.reported ?? ArduinoR4Matrix()
	}

	private var differsFromDevice: Bool {
		guard let draft, let reported = display.frame.reported else { return false }
		return draft != reported
	}

	private var editorFrame: Binding<ArduinoR4Matrix> {
		Binding(
			get: { workingFrame },
			set: { draft = $0 }
		)
	}

	public var body: some View {
		VStack(spacing: 6) {
			Text("Display").font(.headline)
			ArduinoMatrixEditor(
				frame: editorFrame,
				refresh: {
					display.cancelPendingLive()
					draft = nil
				},
				canRefresh: display.frame.reported != nil && !applying,
				apply: apply,
				canApply: canWrite() && !applying,
				highlightApply: differsFromDevice,
				draw: draw,
				cancelDraw: { display.cancelPendingLive() },
				canDraw: canWriteLive(),
				canEdit: !applying
			)
		}
		.frame(maxWidth: 480)
		.onChange(of: display.frame.reported) { _, reported in
			// A matching device report completes the draft, allowing the next
			// RFID-driven frame to appear automatically.
			if let draft, draft == reported { self.draft = nil }
		}
	}

	private func draw(_ frame: ArduinoR4Matrix) {
		guard !applying, canWriteLive() else { return }
		display.requestLive(frame, allowed: canWriteLive, completion: { result in
			if case .notSent(.replaced) = result { return }
			if draft == frame, display.frame.reported == frame { draft = nil }
		})
	}

	private func apply() {
		guard canWrite(), !applying else { return }
		let requested = workingFrame
		display.cancelPendingLive()
		draft = requested
		applying = true
		didApply(requested)
		display.request(requested, allowed: canWrite) { _ in
			applying = false
			if draft == requested, display.frame.reported == requested { draft = nil }
		}
	}
}
