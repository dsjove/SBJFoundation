import SwiftUI
import IoTVendors

/// Edits a local frame. The host decides when to send it.
public struct ArduinoMatrixEditor: View {
	@Binding private var matrix: ArduinoR4Matrix

	public init(frame: Binding<ArduinoR4Matrix>) {
		_matrix = frame
	}

	public var body: some View {
		Grid(horizontalSpacing: 2, verticalSpacing: 2) {
			ForEach(0..<matrix.rows, id: \.self) { row in
				GridRow {
					ForEach(0..<matrix.columns, id: \.self) { column in
						Button {
							matrix[row, column].toggle()
						} label: {
							Circle()
								.fill(matrix[row, column] ? Color.red : Color.secondary.opacity(0.24))
								.aspectRatio(1, contentMode: .fit)
								.contentShape(Rectangle())
						}
						.buttonStyle(.plain)
						.accessibilityLabel("Row \(row + 1), column \(column + 1)")
						.accessibilityValue(matrix[row, column] ? Text("On") : Text("Off"))
					}
				}
			}
		}
		.aspectRatio(1.5, contentMode: .fit)
	}
}
