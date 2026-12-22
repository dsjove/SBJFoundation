import Foundation
import IoTByJove
import SBJLocalization
import SwiftUI

/// Displays the reader's current sample without assigning tags, issuing reads
/// or making assumptions about what the tag identifies.
@MainActor
public struct RFIDReaderView: View {
	private let reader: BLERFIDProducer

	public init(reader: BLERFIDProducer) { self.reader = reader }

	public var body: some View {
		VStack(alignment: .leading, spacing: 4) {
			Label("RFID reader", systemImage: "antenna.radiowaves.left.and.right")
				.font(.headline)
			if let sample = reader.currentRFID {
				Text("Reader \(sample.rfid.reader) · Pass \(sample.count)")
				Text(verbatim: sample.rfid.id.sbjHexFormat()).font(.caption.monospaced())
				Text(sample.date, style: .time)
			} else {
				Text("Waiting for a tag…").foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
