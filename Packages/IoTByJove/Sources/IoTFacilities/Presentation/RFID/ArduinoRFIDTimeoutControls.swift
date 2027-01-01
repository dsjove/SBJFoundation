import Foundation
import SwiftUI
import IoTByJove
import IoTVendors
import SBJLocalization
import SBJStructure

/// Explicit editing of the station's silence fallback, read back through its register.
@MainActor
public struct ArduinoRFIDTimeoutControls: View {
	private let reader: ArduinoRFIDReader
	private let canWrite: @MainActor () -> Bool
	@State private var draft: String?
	@State private var sending = false
	@State private var status = ""

	public init(reader: ArduinoRFIDReader, context: FacilityViewContext, device: BLEDevice? = nil) {
		self.reader = reader
		self.canWrite = { context.canWrite(reader.timeout.controlAddress, on: device) }
	}

	private var reported: UInt32? { reader.timeout.reported }
	private func duration(_ seconds: UInt32) -> String {
		TimeInterval(seconds).timestampString(units: .second ... .minute, minimumWholeFields: 2)
	}
	private var input: Binding<String> {
		.init(get: { draft ?? reported.map(duration) ?? "" },
			set: { draft = $0; status = "" })
	}
	private var requested: UInt32? {
		guard let draft, let seconds = draft.timeInterval(units: .second ... .minute),
			seconds >= 0, seconds <= TimeInterval(ArduinoRFIDReader.maximumTimeoutSeconds) else { return nil }
		return UInt32(seconds)
	}

	private var reportedLabel: some View {
		Text("RFID timeout: \(reported.map { $0 == 0 ? "Off" : duration($0) } ?? "Not reported")")
			.foregroundStyle(reported == nil ? Color.secondary : Color.primary)
			.monospacedDigit()
	}

	private var editor: some View {
		HStack(spacing: 5) {
			TextField("m:ss", text: input)
				#if os(iOS)
				.keyboardType(.numbersAndPunctuation)
				#endif
				.multilineTextAlignment(.trailing)
				.monospacedDigit()
				.frame(width: 88)
				.disabled(sending)
				.accessibilityLabel("RFID timeout, minutes and seconds")
				.help("m:ss; 0:00 disables the silence fallback, not measured departure")
			Text("m:ss · 0 = off").font(.caption).foregroundStyle(.secondary)
			Button("Apply") { apply() }
				.disabled(sending || requested == nil || requested == reported)
		}
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 3) {
			if canWrite() {
				ViewThatFits(in: .horizontal) {
					HStack(spacing: 8) {
						reportedLabel.fixedSize(horizontal: true, vertical: false)
						Spacer(minLength: 0)
						editor
					}
					VStack(alignment: .leading, spacing: 3) {
						reportedLabel
						editor
					}
				}
				if let draft, !draft.isEmpty, requested == nil {
					Text("Enter m:ss or seconds, up to \(duration(ArduinoRFIDReader.maximumTimeoutSeconds)).")
						.font(.caption).foregroundStyle(.secondary)
				}
			} else {
				reportedLabel
			}
			if !status.isEmpty { Text(verbatim: status).font(.caption) }
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.onChange(of: reported) { _, value in
			if let requested, requested == value {
				draft = nil
				status = ""
			}
		}
	}

	private func apply() {
		guard let requested, canWrite(), !sending else { return }
		sending = true
		status = ""
		reader.requestTimeout(requested, allowed: canWrite) { result in
			sending = false
			if reported == requested {
				draft = nil
				status = ""
			} else {
				// ATT acknowledges delivery only; the label above is actual feedback.
				if case .responseReceived = result {
					status = "Write delivered; verify reported timeout."
				} else {
					status = result.presentedValue
				}
			}
		}
	}
}
