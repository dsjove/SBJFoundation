import SwiftUI
import IoTVendors
import IoTByJove
import SBJLocalization

struct CubeNameEditor: View {
	let cube: CircuitCube
	let device: BLEDevice
	@State private var draft: String
	@State private var working = false
	@State private var status = ""

	init(cube: CircuitCube, device: BLEDevice) {
		self.cube = cube
		self.device = device
		_draft = State(initialValue: device.name)
	}

	var body: some View {
		let field = CircuitCubeNomenclature.cubeName
		VStack(spacing: 8) {
			VStack(alignment: .leading) {
				if let value = device.advertisedName { Text("Advertised: \(value)") }
				if let value = device.peripheralName { Text("CoreBluetooth: \(value)") }
				if let value = device.reportedName { Text("Cube: \(value)") }
			}
			.font(.caption)
			.foregroundStyle(.secondary)
			TextField(field.title, text: $draft)
				#if os(iOS) || os(visionOS)
				.autocorrectionDisabled()
				.textInputAutocapitalization(.never)
				#endif
				.accessibility(field)
				.onChange(of: draft) { _, _ in
					if !working { status = "" }
				}
			if !CircuitCube.isValidName(draft), let hint = field.summary {
				Text(hint).font(.caption)
			}
			Button(CircuitCubeNomenclature.cubeApplyName.title) {
				apply()
			}
			.accessibility(CircuitCubeNomenclature.cubeApplyName)
			.disabled(!CircuitCube.isValidName(draft))
			Button(CircuitCubeNomenclature.cubeReadName.title) {
				read()
			}
			.accessibility(CircuitCubeNomenclature.cubeReadName)
			if !status.isEmpty { Text(status).font(.caption) }
		}
		.disabled(working)
	}

	private func apply() {
		guard !working else { return }
		let requested = draft
		working = true
		status = "Verifying name…"
		Task {
			switch await cube.rename(requested) {
			case .verified: status = "Name verified."
			case .invalidName: status = "Invalid name."
			case .rejected: status = "The cube rejected the name."
			case .unconfirmed: status = "Rename unconfirmed. Try Read Name."
			case .mismatch(let stored): status = "The cube returned “\(stored)”."
			}
			working = false
		}
	}

	private func read() {
		guard !working else { return }
		working = true
		status = "Reading name…"
		Task {
			let value = await cube.name()
			if !value.isEmpty { draft = value }
			status = value.isEmpty ? "No valid name received." : ""
			working = false
		}
	}
}
