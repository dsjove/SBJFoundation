import Foundation
import SwiftUI
import IoTByJove
import IoTVendors
#if !os(watchOS) && !os(tvOS)
import UniformTypeIdentifiers
import ImageIO
#endif

/// Registry editing is independent of connection lifetime. All changes are
/// validated as a whole; the app owns persistence and recipient policy.
@MainActor
public struct FacilityRegistryView: View {
	private let registry: FacilityRegistry
	private let repository: FacilityRepository
	private let canEdit: Bool
	@State private var editing: FacilityRegistryRecord?
	@Environment(\.dismiss) private var dismiss

	public init(registry: FacilityRegistry, repository: FacilityRepository, canEdit: Bool = true) {
		self.registry = registry
		self.repository = repository
		#if os(watchOS)
		self.canEdit = false
		#else
		self.canEdit = canEdit
		#endif
	}

	public var body: some View {
		NavigationStack {
			List {
				Section("Registered facilities") {
					if registry.records.isEmpty { Text("No registered facilities").foregroundStyle(.secondary) }
					ForEach(registry.records.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }) { record in
						if canEdit { Button { editing = record } label: { row(record) } }
						else { row(record) }
					}
				}
			}
			.navigationTitle("Facility Registry")
			.toolbar {
				ToolbarItem(placement: .primaryAction) {
					if canEdit {
						Button { editing = .init() } label: { Label("New facility", systemImage: "plus") }
					}
				}
				ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
			}
			#if !os(watchOS)
			.sheet(item: $editing) { record in
				FacilityRegistrationEditor(
					record: record, registry: registry, repository: repository, canEdit: canEdit
				)
			}
			#endif
		}
		#if os(macOS)
		.frame(minWidth: 480, idealWidth: 620, minHeight: 420)
		#endif
	}


	private func row(_ record: FacilityRegistryRecord) -> some View {
		HStack(spacing: 10) {
			FacilityRegistryIcon(record: record)
				.frame(width: 40, height: 36)
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 2) {
				Text(record.displayName)
				Text(record.identity.title).font(.caption.monospaced()).lineLimit(1).foregroundStyle(.secondary)
				if let tag = record.secondaryRFID {
					Text("RFID: \(tag.registryHex)").font(.caption.monospaced()).foregroundStyle(.secondary)
				}
			}
			Spacer()
		}
	}
}

#if !os(watchOS)
@MainActor
public struct FacilityRegistrationEditor: View {
	private enum IdentityKind: String, CaseIterable, Identifiable {
		case assigned = "Assigned", rfid = "RFID", name = "Name", hardware = "Hardware"
		var id: Self { self }
	}
	private let existing: Bool
	private let original: FacilityRegistryRecord
	private let registry: FacilityRegistry
	private let repository: FacilityRepository
	private let canEdit: Bool
	@State private var draft: FacilityRegistryRecord
	@State private var identityKind: IdentityKind
	@State private var identityName = ""
	@State private var hardwareNamespace = ""
	@State private var hardwareValue = ""
	@State private var tagText: String
	@State private var name: String
	@State private var matrix: ArduinoR4Matrix
	@State private var hasMatrix: Bool
	@State private var error: String?
	@State private var matchedRecord: FacilityRegistryRecord?
	@State private var nameMatchedBinding: FacilityRegistryBinding?
	@State private var matchMessage: String?
	@State private var deleting = false
	#if !os(watchOS) && !os(tvOS)
	@State private var importing = false
	#endif
	@Environment(\.dismiss) private var dismiss

	public init(record: FacilityRegistryRecord, registry: FacilityRegistry, repository: FacilityRepository,
		canEdit: Bool = true) {
		self.existing = registry.record(id: record.id) != nil
		self.original = record
		self.registry = registry
		self.repository = repository
		self.canEdit = canEdit
		_draft = State(initialValue: record)
		_tagText = State(initialValue: record.rfid?.registryHex ?? "")
		_name = State(initialValue: record.name ?? "")
		_matrix = State(initialValue: record.matrix ?? ArduinoR4Matrix())
		_hasMatrix = State(initialValue: record.matrix != nil)
		switch record.identity {
			case .assigned: _identityKind = State(initialValue: .assigned)
			case .rfid: _identityKind = State(initialValue: .rfid)
			case .name(let value):
				_identityKind = State(initialValue: .name)
				_identityName = State(initialValue: value)
			case .hardware(let namespace, let value):
				_identityKind = State(initialValue: .hardware)
				_hardwareNamespace = State(initialValue: namespace)
				_hardwareValue = State(initialValue: value)
		}
	}

	public var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 14) {
					Text("Identification").font(.headline)
					Picker("Stable identity", selection: $identityKind) {
						ForEach(IdentityKind.allCases) { Text($0.rawValue).tag($0) }
					}
					switch identityKind {
						case .assigned: Text(assignedIdentity.title).font(.caption.monospaced()).textSelectionIfAvailable()
						case .rfid: EmptyView()
						case .name: TextField("Stable identification name", text: $identityName)
						case .hardware:
							TextField("Identifier namespace", text: $hardwareNamespace)
							TextField("Hardware identifier", text: $hardwareValue)
					}
					TextField(identityKind == .rfid ? "RFID identity (hex)" : "Optional RFID (hex)", text: $tagText)
						.font(.body.monospaced())

					TextField("Optional display name", text: $name)
					Divider()
					Text("Facility association").font(.headline)
					let bindings = availableBindings
					Picker("Logical facility", selection: $draft.binding) {
						Text("None").tag(nil as FacilityRegistryBinding?)
						if let binding = draft.binding, !bindings.contains(where: { $0.binding == binding }) {
							Text("Existing association").tag(Optional(binding))
						}
						ForEach(bindings) { item in
							Text(item.title).tag(Optional(item.binding))
						}
					}
					if original.binding == nil && !tagText.isEmpty {
						Button("Match by name", action: matchByName)
						if let other = matchedRecord, draft.binding == other.binding {
							Text("Save will combine this RFID with \(other.displayName).")
								.font(.caption).foregroundStyle(.secondary)
						} else if let matchMessage {
							Text(matchMessage).font(.caption).foregroundStyle(.secondary)
						}
					}
					if original.publishesRFIDRegistry {
						Toggle("Publish registry to this station", isOn: $draft.publishesRFIDRegistry)
					}
					Divider()
					Text("PNG image").font(.headline)
					HStack {
						FacilityRegistryIcon(record: draft).frame(width: 84, height: 64)
						#if !os(watchOS) && !os(tvOS)
						Button("Import PNG…") { importing = true }
						#endif
						if draft.png != nil { Button("Remove PNG") { draft.png = nil } }
					}
					Divider()
					Toggle("Matrix image", isOn: $hasMatrix)
					if hasMatrix {
						ArduinoMatrixEditor(frame: $matrix, canEdit: canEdit)
							.frame(maxWidth: 480)
					}
				}
				.disabled(!canEdit)
				.padding(12)
				if existing && canEdit {
					Button("Delete registration", role: .destructive) { deleting = true }.padding()
				}
			}
			.navigationTitle(existing ? "Edit Facility" : "New Facility")
			.toolbar {
				ToolbarItem(placement: .cancellationAction) { Button(canEdit ? "Cancel" : "Done") { dismiss() } }
				ToolbarItem(placement: .confirmationAction) {
					if canEdit { Button("Save", action: save) }
				}
			}
			.confirmationDialog("Delete this registration?", isPresented: $deleting, titleVisibility: .visible) {
				Button("Delete registration", role: .destructive) { registry.remove(original.id); dismiss() }
			} message: { Text("The equipment identification and images will be removed from this document.") }
			.alert("Registration not saved", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
				Button("OK", role: .cancel) { error = nil }
			} message: { Text(error ?? "") }
			#if !os(watchOS) && !os(tvOS)
			.fileImporter(isPresented: $importing, allowedContentTypes: [.png]) { result in
				do {
					let url = try result.get()
					let accessed = url.startAccessingSecurityScopedResource()
					defer { if accessed { url.stopAccessingSecurityScopedResource() } }
					let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
					guard size > 0, size <= 8 * 1024 * 1024 else { throw FacilityRegistry.Conflict.invalidPNG }
					let bytes = try Data(contentsOf: url)
					guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
						CGImageSourceGetStatus(source) == .statusComplete,
						CGImageSourceGetType(source).map({ $0 as String }) == UTType.png.identifier,
						let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
						let width = properties[kCGImagePropertyPixelWidth] as? Int,
						let height = properties[kCGImagePropertyPixelHeight] as? Int,
						width > 0, height > 0, width <= 4096, height <= 4096 else { throw FacilityRegistry.Conflict.invalidPNG }
					draft.png = bytes
				} catch { self.error = error.localizedDescription }
			}
			#endif
		}
		#if os(macOS)
		.frame(minWidth: 420, idealWidth: 560, minHeight: 450)
		#endif
	}

	private var assignedIdentity: FacilityRegistryIdentity {
		if case .assigned = original.identity { return original.identity }
		return .assigned(original.id)
	}

	private struct BindingChoice: Identifiable {
		let binding: FacilityRegistryBinding
		let title: String
		var id: FacilityRegistryBinding { binding }
	}

	private func bindingForEntry(_ entry: FacilityEntry) -> FacilityRegistryBinding {
		let repeated = repository.facilities.filter { $0.id.facility == entry.id.facility }.count > 1
		// Per-device projected roles can be reused by a different peripheral.
		let scopedRole = entry.facility.bleDevice != nil && entry.id.facility != entry.id.device
		return .init(facility: entry.id.facility, sourceDevice: repeated || scopedRole ? entry.id.device : nil)
	}

	private var availableBindings: [BindingChoice] {
		var seen = Set<FacilityRegistryBinding>()
		var choices: [BindingChoice] = repository.facilities.compactMap { entry in
			let owner = registry.record(for: entry.id)
			if let owner, owner.id != original.id, owner.id != matchedRecord?.id { return nil }
			let binding = owner?.binding ?? bindingForEntry(entry)
			guard seen.insert(binding).inserted else { return nil }
			return .init(binding: binding, title: "\(entry.name) · \(entry.id.facility.uuidString.prefix(8))")
		}
		if let other = matchedRecord, let binding = other.binding, seen.insert(binding).inserted {
			choices.append(.init(binding: binding, title: "\(other.displayName)"))
		}
		return choices
	}

	private func matchByName() {
		if let nameMatchedBinding, draft.binding == nameMatchedBinding { draft.binding = nil }
		nameMatchedBinding = nil
		matchedRecord = nil
		matchMessage = nil
		let search = DeviceNames.usable(name) ?? (identityKind == .name ? DeviceNames.usable(identityName) : nil)
		guard let search else { matchMessage = "Enter the train’s name first."; return }
		let discovered = repository.facilities.map { entry in
			(name: entry.name, binding: registry.record(for: entry.id)?.binding ?? bindingForEntry(entry))
		}
		let matches = registry.nameMatches(search, discovered: discovered)
		guard matches.count == 1, let binding = matches.first else {
			matchMessage = matches.isEmpty ? "No facility with that exact name." : "More than one facility has that name. Use a unique name or select the logical facility."
			return
		}
		if let owner = registry.record(binding: binding), owner.id != original.id {
			guard owner.rfid == nil, !owner.publishesRFIDRegistry else {
				matchMessage = "The matching facility already has an RFID or registry publication permission."
				return
			}
			matchedRecord = owner
		} else {
			matchedRecord = nil
		}
		draft.binding = binding
		nameMatchedBinding = binding
		matchMessage = "Matched \(search). Save to associate."
	}

	private func save() {
		do {
			let tag = try Data.registryTag(tagText)
			switch identityKind {
				case .assigned: draft.identity = assignedIdentity
				case .rfid:
					guard let tag else { throw FacilityRegistry.Conflict.invalidRFID }
					draft.identity = .rfid(tag)
				case .name: draft.identity = .name(identityName)
				case .hardware: draft.identity = .hardware(namespace: hardwareNamespace, value: hardwareValue)
			}
			draft.secondaryRFID = identityKind == .rfid ? nil : tag
			draft.name = DeviceNames.usable(name)
			draft.matrix = hasMatrix ? matrix : nil
			if draft.binding != original.binding { draft.publishesRFIDRegistry = false }
			// Do not resurrect a record deleted in another scene while editing.
			if existing && registry.record(id: original.id) != original {
				throw CocoaError(.fileWriteUnknown)
			}
			if let other = matchedRecord, draft.binding == other.binding {
				try registry.mergeRFIDRegistration(draft, with: other)
			} else {
				try registry.save(draft)
			}
			dismiss()
		} catch { self.error = error.localizedDescription }
	}
}

#endif

private extension Data {
	var registryHex: String { map { String(format: "%02X", $0) }.joined(separator: " ") }
	static func registryTag(_ text: String) throws -> Data? {
		let cleaned = text.filter { !$0.isWhitespace && $0 != ":" && $0 != "-" }
		guard !cleaned.isEmpty else { return nil }
		guard cleaned.count.isMultiple(of: 2), cleaned.count <= CountedBytes.maximumByteCount * 2 else {
			throw FacilityRegistry.Conflict.invalidRFID
		}
		var bytes = Data(), cursor = cleaned.startIndex
		while cursor < cleaned.endIndex {
			let end = cleaned.index(cursor, offsetBy: 2)
			guard let value = UInt8(cleaned[cursor..<end], radix: 16) else { throw FacilityRegistry.Conflict.invalidRFID }
			bytes.append(value)
			cursor = end
		}
		guard bytes.contains(where: { $0 != 0 }) else { throw FacilityRegistry.Conflict.invalidRFID }
		return bytes
	}
}

private extension View {
	@ViewBuilder func textSelectionIfAvailable() -> some View {
		#if os(macOS) || os(iOS) || os(visionOS)
		textSelection(.enabled)
		#else
		self
		#endif
	}
}
