import SwiftUI
import IoTByJove

/// Separate app label edits from hardware API operations.
@MainActor
public struct FacilityNameEditor: View {
	private let facility: any Facility
	private let saveReported: (String?) -> Void
	@State private var reportedDraft: String

	public init(facility: any Facility, saveReported: @escaping (String?) -> Void = { _ in }) {
		self.facility = facility
		self.saveReported = saveReported
		_reportedDraft = State(initialValue: facility.names.reported ?? "")
	}

	public var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			let named = facility.names
			Group {
				Text("Reported name").font(.headline)
				TextField("Application label", text: $reportedDraft)
				HStack {
					Button("Apply label") {
						named.reported = reportedDraft
						saveReported(named.reported)
					}
					Button("Clear") {
						named.reported = nil
						reportedDraft = ""
						saveReported(nil)
					}
				}
			}
			if named.canReadAPIName || named.canWriteAPIName {
				Divider()
				APINameEditor(api: named)
			}
		}
		.padding(8)
		.frame(idealWidth: 300)
	}
}

@MainActor
struct APINameEditor: View {
	private let api: DeviceNames
	@State private var draft: String
	@State private var working = false
	@State private var status = ""
	@State private var loaded = false

	init(api: DeviceNames) {
		self.api = api
		_draft = State(initialValue: api.api ?? "")
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("API name").font(.headline)
			TextField("Vendor name", text: $draft)
				#if os(iOS) || os(visionOS)
				.autocorrectionDisabled()
				.textInputAutocapitalization(.never)
				#endif
				.disabled(!api.canWriteAPIName)
				.onChange(of: draft) { _, _ in
					if !working, draft != api.api { status = "" }
				}
			HStack {
				if api.canReadAPIName {
					Button("Read") { read() }
				}
				if api.canWriteAPIName {
					Button("Apply to device") { apply() }
				}
			}
			if !status.isEmpty { Text(status).font(.caption) }
			if api.reported != nil {
				Text("The reported name takes precedence in the device list.")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.disabled(working)
		.onAppear {
			guard !loaded else { return }
			loaded = true
			if api.canReadAPIName { read() }
		}
	}

	private func read() {
		guard !working, api.canReadAPIName else { return }
		working = true
		status = "Reading name…"
		Task {
			if let value = await api.readAPIName() {
				draft = value
				status = ""
			} else {
				status = "No valid name received."
			}
			working = false
		}
	}

	private func apply() {
		guard !working, api.canWriteAPIName else { return }
		let requested = draft
		working = true
		status = "Writing name…"
		Task {
			switch await api.writeAPIName(requested) {
			case .verified(let stored):
				draft = stored
				status = "Name verified."
			case .invalidName:
				status = "No valid vendor name remains."
			case .unverified(let stored, let writeError):
				let verification = stored.map { "Device still reports “\($0)”. The requested name was not verified." }
					?? "Name was not verified. No valid readback."
				status = [writeError, verification].compactMap { $0 }.joined(separator: " ")
			case .unsupported: status = "Name writing is not supported."
			}
			working = false
		}
	}
}
