import Foundation
import SwiftUI
import ImageIO

/// Shared presentation for registered equipment; PNG, then matrix, then
/// the facility-defined default. No connection or filesystem ownership.
@MainActor
public struct FacilityRegistryIcon: View {
	private let record: FacilityRegistryRecord?
	private let fallback: FacilityIcon

	public init(record: FacilityRegistryRecord?, fallback: FacilityIcon = .generic) {
		self.record = record
		self.fallback = fallback
	}

	public var body: some View {
		if let data = record?.png,
			let source = CGImageSourceCreateWithData(data as CFData, nil),
			let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
				kCGImageSourceCreateThumbnailFromImageAlways: true,
				kCGImageSourceThumbnailMaxPixelSize: 256,
				kCGImageSourceCreateThumbnailWithTransform: true
			] as CFDictionary) {
			Image(decorative: image, scale: 1).resizable().scaledToFit()
		} else if let matrix = record?.matrix {
			ArduinoMatrixView(frame: matrix)
		} else {
			fallback.image.resizable().scaledToFit()
		}
	}
}
