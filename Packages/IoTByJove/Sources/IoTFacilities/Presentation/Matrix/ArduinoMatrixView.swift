import SwiftUI
import IoTVendors

/// A value-only rendering of a matrix. It has no editing or transport behavior.
@MainActor
public struct ArduinoMatrixView: View {
	private let frame: ArduinoR4Matrix

	public init(frame: ArduinoR4Matrix) {
		self.frame = frame
	}

	public var body: some View {
		ArduinoMatrixGrid(frame: frame, toggle: nil)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel("LED matrix")
			.accessibilityValue("\(litCount) of \(frame.rows * frame.columns) pixels on")
	}

	private var litCount: Int {
		(0..<frame.rows).reduce(0) { count, row in
			count + (0..<frame.columns).filter { frame[row, $0] }.count
		}
	}
}

/// Shared rendering; only the editor supplies pixel actions.
@MainActor
struct ArduinoMatrixGrid: View {
	private let frame: ArduinoR4Matrix
	private let toggle: (@MainActor (Int, Int) -> Void)?

	init(frame: ArduinoR4Matrix, toggle: (@MainActor (Int, Int) -> Void)?) {
		self.frame = frame
		self.toggle = toggle
	}

	var body: some View {
		GeometryReader { geometry in
			let side = min(geometry.size.width / CGFloat(frame.columns), geometry.size.height / CGFloat(frame.rows))
			Grid(horizontalSpacing: 0, verticalSpacing: 0) {
				ForEach(0..<frame.rows, id: \.self) { row in
					GridRow {
						ForEach(0..<frame.columns, id: \.self) { column in
							cell(row: row, column: column, side: side)
						}
					}
				}
			}
			.frame(width: side * CGFloat(frame.columns), height: side * CGFloat(frame.rows))
			.background(Color(red: 0.05, green: 0.10, blue: 0.23))
			.clipShape(.rect(cornerRadius: side * 0.25))
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
		.aspectRatio(CGFloat(frame.columns) / CGFloat(frame.rows), contentMode: .fit)
	}

	@ViewBuilder
	private func cell(
		row: Int,
		column: Int,
		side: CGFloat
	) -> some View {
		let pixel = ArduinoMatrixPixel(lit: frame[row, column], side: side)
		if let toggle {
			#if os(tvOS) || os(watchOS)
			Button { toggle(row, column) } label: { pixel }
				.buttonStyle(.plain)
				.accessibilityLabel("Row \(row + 1), column \(column + 1)")
				.accessibilityValue(frame[row, column] ? Text("On") : Text("Off"))
			#else
			pixel
				.accessibilityElement(children: .ignore)
				.accessibilityLabel("Row \(row + 1), column \(column + 1)")
				.accessibilityValue(frame[row, column] ? Text("On") : Text("Off"))
				.accessibilityAddTraits(.isButton)
				.accessibilityAction { toggle(row, column) }
			#endif
		} else {
			pixel
		}
	}
}

@MainActor
private struct ArduinoMatrixPixel: View {
	private let lit: Bool
	private let side: CGFloat

	init(lit: Bool, side: CGFloat) {
		self.lit = lit
		self.side = side
	}

	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: side * 0.06)
				.fill(Color.gray.opacity(0.5))
				.overlay {
					RoundedRectangle(cornerRadius: side * 0.06)
						.strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
				}
				.frame(width: side * 0.38, height: side * 0.70)
				.rotationEffect(.degrees(45))
			Circle()
				.fill(RadialGradient(
					colors: [.yellow, .orange, .red],
					center: .center,
					startRadius: 0,
					endRadius: side * 0.40
				))
				.frame(width: side * 0.82, height: side * 0.82)
				.opacity(lit ? 1 : 0)
		}
		.frame(width: side, height: side)
		.contentShape(Rectangle())
	}
}
