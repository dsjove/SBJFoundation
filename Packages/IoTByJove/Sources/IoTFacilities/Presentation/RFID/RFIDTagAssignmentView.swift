import Foundation
import SwiftUI
import IoTByJove
import SBJLocalization

@MainActor
public struct RFIDTagAssignmentView: View {
	private let reader: BLERFIDProducer
	private let device: BLEDevice
	private let locations: RFIDLocations
	private let repository: FacilityRepository
	private let eligible: (FacilityEntry) -> Bool
	private let didChange: () -> Void

	public init(
		reader: BLERFIDProducer,
		device: BLEDevice,
		locations: RFIDLocations,
		repository: FacilityRepository,
		eligible: @escaping (FacilityEntry) -> Bool,
		didChange: @escaping () -> Void
	) {
		self.reader = reader
		self.device = device
		self.locations = locations
		self.repository = repository
		self.eligible = eligible
		self.didChange = didChange
	}

	private var candidates: [FacilityEntry] {
		var seen: Set<UUID> = []
		return repository.facilities.filter {
			!$0.isRemoved && eligible($0) && locations.assignments[$0.id.device] == nil
				&& seen.insert($0.id.device).inserted
		}
	}
	@State private var message = ""

	public var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			RFIDReaderView(reader: reader)
			if let sample = reader.currentRFID {
				if let paired = locations.assignments.first(where: { $0.value == sample.rfid.id }) {
					Text("Assigned to \(locations.names[paired.key] ?? "Equipment") · \(paired.key.uuidString.prefix(6))")
				} else {
					Text("Choose discovered equipment to identify by this tag.")
					ForEach(candidates) { entry in
						Button("Assign to \(entry.name) · \(entry.id.device.uuidString.prefix(6))") {
						guard reader.currentRFID?.rfid.id == sample.rfid.id, !entry.isRemoved, eligible(entry) else { return }
						do {
							try locations.assign(tag: sample.rfid.id, to: entry.id.device, name: entry.name)
							locations.record(sample, station: device.id, location: device.name)
							didChange()
							message = ""
						} catch { message = "Tag or equipment already assigned." }
						}
					}
				}
			}
			if !message.isEmpty { Text(message) }
			ForEach(locations.assignments.keys.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
				Button("Forget \(locations.names[id] ?? "Equipment") · \(id.uuidString.prefix(6))", role: .destructive) {
					locations.unassign(id)
					didChange()
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}

}
