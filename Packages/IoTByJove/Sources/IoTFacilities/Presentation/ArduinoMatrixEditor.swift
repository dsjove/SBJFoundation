import SwiftUI
import IoTVendors
import SBJLocalization

/// Edits a local frame. Neither drawing nor shifting sends hardware commands.
@MainActor
public struct ArduinoMatrixEditor: View {
	@Binding private var matrix: ArduinoR4Matrix
	@State private var mode: ArduinoMatrixGesture.Mode = .draw
	@State private var wrap = true
	#if !os(tvOS) && !os(watchOS)
	@State private var exporting = false
	#endif
	#if !os(tvOS) && !os(watchOS)
	@State private var stroke = ArduinoMatrixGesture()
	@GestureState private var dragging = false
	@State private var started = false
	#endif

	public init(frame: Binding<ArduinoR4Matrix>) {
		_matrix = frame
	}

	public var body: some View {
		VStack(spacing: 8) {
			#if !os(tvOS) && !os(watchOS)
			Picker("Tool", selection: $mode) {
				Label("Draw", systemImage: "pencil").tag(ArduinoMatrixGesture.Mode.draw)
				Label("Move", systemImage: "arrow.up.and.down.and.arrow.left.and.right").tag(ArduinoMatrixGesture.Mode.scroll)
			}
			.pickerStyle(.segmented)
			#endif
			matrixSurface
			fillControls
			moveControls
			Toggle("Wrap around", isOn: $wrap)
			#if !os(tvOS) && !os(watchOS)
			Button { exporting = true } label: {
				Label("Export frame", systemImage: "square.and.arrow.up")
			}
			#endif
		}
		#if !os(tvOS) && !os(watchOS)
		.sheet(isPresented: $exporting) {
			ArduinoMatrixExportView(frame: matrix)
		}
		#endif
	}

	@ViewBuilder
	private var matrixSurface: some View {
		#if os(tvOS) || os(watchOS)
		ArduinoMatrixGrid(frame: matrix, toggle: toggle)
		#else
		GeometryReader { geometry in
			let side = min(geometry.size.width / CGFloat(matrix.columns), geometry.size.height / CGFloat(matrix.rows))
			let origin = CGPoint(
				x: (geometry.size.width - side * CGFloat(matrix.columns)) / 2,
				y: (geometry.size.height - side * CGFloat(matrix.rows)) / 2
			)
			ArduinoMatrixGrid(frame: matrix, toggle: toggle)
				.frame(width: geometry.size.width, height: geometry.size.height)
				.contentShape(Rectangle())
				.highPriorityGesture(
					DragGesture(minimumDistance: 0)
						.updating($dragging) { _, active, _ in active = true }
						.onChanged { drag in
							guard side > 0 else { return }
							if !started {
								started = true
								update(drag.startLocation, origin: origin, side: side)
							}
							update(drag.location, origin: origin, side: side)
						}
						.onEnded { _ in resetGesture() }
				)
		}
		.aspectRatio(CGFloat(matrix.columns) / CGFloat(matrix.rows), contentMode: .fit)
		.onChange(of: dragging) { _, active in
			if !active { resetGesture() }
		}
		.onChange(of: mode) { _, _ in resetGesture() }
		#endif
	}

	private func toggle(_ row: Int, _ column: Int) {
		matrix[row, column].toggle()
	}

	#if !os(tvOS) && !os(watchOS)
	private func update(
		_ location: CGPoint,
		origin: CGPoint,
		side: CGFloat
	) {
		var frame = matrix
		stroke.update(
			column: Double((location.x - origin.x) / side),
			row: Double((location.y - origin.y) / side),
			mode: mode,
			wrap: wrap,
			matrix: &frame
		)
		if frame != matrix { matrix = frame }
	}

	private func resetGesture() {
		stroke = ArduinoMatrixGesture()
		started = false
	}
	#endif

	private var fillControls: some View {
		ViewThatFits(in: .horizontal) {
			HStack {
				Button("Clear") { matrix.fill(.off) }
				Button("Fill") { matrix.fill(.on) }
				Button("Invert") { matrix.fill(.toggle) }
				Button("Random") { matrix.fill(.random) }
			}
			VStack {
				HStack {
					Button("Clear") { matrix.fill(.off) }
					Button("Fill") { matrix.fill(.on) }
				}
				HStack {
					Button("Invert") { matrix.fill(.toggle) }
					Button("Random") { matrix.fill(.random) }
				}
			}
		}
		.controlSize(.small)
	}

	private var moveControls: some View {
		ViewThatFits(in: .horizontal) {
			HStack {
				horizontalMoves
				verticalMoves
			}
			VStack {
				horizontalMoves
				verticalMoves
			}
		}
		.controlSize(.small)
	}

	private var horizontalMoves: some View {
		HStack {
			shiftButton("Shift left", icon: "arrow.left", columns: true, increment: -1)
			shiftButton("Shift right", icon: "arrow.right", columns: true, increment: 1)
			Button { matrix.flip(true, false) } label: {
				Label("Mirror horizontally", systemImage: "arrow.left.and.right").labelStyle(.iconOnly)
			}
		}
	}

	private var verticalMoves: some View {
		HStack {
			shiftButton("Shift up", icon: "arrow.up", columns: false, increment: -1)
			shiftButton("Shift down", icon: "arrow.down", columns: false, increment: 1)
			Button { matrix.flip(false, true) } label: {
				Label("Mirror vertically", systemImage: "arrow.up.and.down").labelStyle(.iconOnly)
			}
		}
	}

	private func shiftButton(
		_ title: String,
		icon: String,
		columns: Bool,
		increment: Int
	) -> some View {
		Button {
			matrix.scroll(columns, increment, wrap ? nil : false)
		} label: {
			Label(title, systemImage: icon).labelStyle(.iconOnly)
		}
	}
}

#if !os(tvOS) && !os(watchOS)
@MainActor
private struct ArduinoMatrixExportView: View {
	private enum Language: String, CaseIterable, Identifiable {
		case cpp = "C++"
		case swift = "Swift"
		case json = "JSON"

		var id: String { rawValue }
	}

	let frame: ArduinoR4Matrix
	@State private var name = "matrix"
	@State private var language: Language = .cpp
	@Environment(\.dismiss) private var dismiss

	private var exported: String {
		let identifier = name.sanitizeCVariableName
		switch language {
		case .cpp: return frame.exportCPP(name: identifier)
		case .swift: return frame.exportSwift(name: identifier)
		case .json: return frame.exportJSON(name: identifier)
		}
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Export matrix").font(.headline)
			TextField("Variable name", text: $name)
				.autocorrectionDisabled()
			Picker("Language", selection: $language) {
				ForEach(Language.allCases) { value in
					Text(value.rawValue).tag(value)
				}
			}
			.pickerStyle(.segmented)
			ScrollView {
				Text(verbatim: exported)
					.font(.system(.body, design: .monospaced))
					.textSelection(.enabled)
					.frame(maxWidth: .infinity, alignment: .leading)
			}
			.frame(minHeight: 100)
			HStack {
				Button("Done") { dismiss() }
				Spacer()
				ShareLink(item: exported)
			}
		}
		.padding(12)
		#if os(macOS)
		.frame(minWidth: 360, idealWidth: 480, minHeight: 240, idealHeight: 300)
		#endif
	}
}
#endif
