import IoTByJove
import IoTVendors
import SBJLocalization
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
			Text("Matrix display").font(.headline)
			if let frame = display.frame.reported {
				ArduinoMatrixView(frame: frame)
			} else {
				Text("No frame reported").foregroundStyle(.secondary)
			}
		}
	}
}

/// Embedded device editor. Until the first edit, the working frame follows reported feedback.
@MainActor
public struct ArduinoMatrixControls: View {
	private let display: ArduinoDisplay
	private let canWrite: () -> Bool
	@State private var draft: ArduinoR4Matrix?
	@State private var status = ""
	@State private var applying = false

	public init(display: ArduinoDisplay, canWrite: @escaping () -> Bool = { true }) {
		self.display = display
		self.canWrite = canWrite
	}

	/// Explicitly select another device for a multi-peripheral facility.
	public init(
		display: ArduinoDisplay,
		context: FacilityViewContext,
		device: BLEDevice? = nil
	) {
		self.init(display: display, canWrite: { context.canWrite(display.frame.controlAddress, on: device) })
	}

	private var workingFrame: ArduinoR4Matrix {
		draft ?? display.frame.reported ?? ArduinoR4Matrix()
	}

	private var editorFrame: Binding<ArduinoR4Matrix> {
		Binding(
			get: { workingFrame },
			set: { draft = $0 }
		)
	}

	public var body: some View {
		VStack(spacing: 6) {
			Text("Matrix display").font(.headline)
			if draft == nil, display.frame.reported == nil {
				Text("No frame reported").font(.caption).foregroundStyle(.secondary)
			}
			ArduinoMatrixEditor(frame: editorFrame)
			ViewThatFits(in: .horizontal) {
				HStack { actions }
				VStack { actions }
			}
			if !status.isEmpty {
				Text(verbatim: status).font(.caption)
			}
		}
		.frame(maxWidth: 480)
	}

	@ViewBuilder
	private var actions: some View {
		if display.frame.reported != nil {
			Button("Load reported frame") {
				draft = nil
				status = ""
			}
			.disabled(applying)
		}
		Button("Apply") { apply() }
			.disabled(!canWrite() || applying)
	}

	private func apply() {
		guard canWrite(), !applying else { return }
		let requested = workingFrame
		draft = requested
		applying = true
		status = "Sending frame…"
		display.frame.send(requested) { result in
			status = result.presentedValue
			applying = false
		}
	}
}
