import SwiftUI
import IoTVendors
import SBJLocalization
#if !os(tvOS) && !os(watchOS)
import UniformTypeIdentifiers
import CoreTransferable
import Foundation
#endif

/// Edits a local draft in Sketch and Move. Draw optionally forwards complete
/// frames to an application-supplied live endpoint; the editor owns no device.
@MainActor
public struct ArduinoMatrixEditor: View {
	@Binding private var draft: ArduinoR4Matrix
	private let refresh: (@MainActor () -> Void)?
	private let canRefresh: Bool
	private let apply: (@MainActor () -> Void)?
	private let canApply: Bool
	private let highlightApply: Bool
	private let draw: (@MainActor (ArduinoR4Matrix) -> Void)?
	private let cancelDraw: @MainActor () -> Void
	private let canDraw: Bool
	private let canEdit: Bool
	@State private var mode: ArduinoMatrixGesture.Mode = .sketch
	@State private var wrap = true
	#if !os(tvOS) && !os(watchOS)
	@State private var exporting = false
	#endif
	#if !os(tvOS) && !os(watchOS)
	@State private var stroke = ArduinoMatrixGesture()
	@GestureState private var dragging = false
	@State private var started = false
	#endif

	public init(
		frame: Binding<ArduinoR4Matrix>,
		refresh: (@MainActor () -> Void)? = nil,
		canRefresh: Bool = true,
		apply: (@MainActor () -> Void)? = nil,
		canApply: Bool = true,
		highlightApply: Bool = false,
		draw: (@MainActor (ArduinoR4Matrix) -> Void)? = nil,
		cancelDraw: @escaping @MainActor () -> Void = {},
		canDraw: Bool = true,
		canEdit: Bool = true
	) {
		_draft = frame
		self.refresh = refresh
		self.canRefresh = canRefresh
		self.apply = apply
		self.canApply = canApply
		self.highlightApply = highlightApply
		self.draw = draw
		self.cancelDraw = cancelDraw
		self.canDraw = canDraw
		self.canEdit = canEdit
	}

	private var liveAvailable: Bool { draw != nil && canDraw }

	/// All edit tools use the same complete-frame path. Selecting a mode,
	/// reading feedback, refreshing or exporting never transmits a frame.
	private var matrix: ArduinoR4Matrix {
		get { draft }
		nonmutating set {
			guard canEdit, newValue != draft else { return }
			draft = newValue
			if mode.sendsLiveFrame && liveAvailable { draw?(newValue) }
		}
	}

	private func selectMode(_ next: ArduinoMatrixGesture.Mode) {
		guard next != mode, next != .draw || liveAvailable else { return }
		if mode.sendsLiveFrame { cancelDraw() }
		mode = next
		#if !os(tvOS) && !os(watchOS)
		resetGesture()
		#endif
	}

	public var body: some View {
		VStack(spacing: 8) {
			matrixSurface.disabled(!canEdit)
			editorTools
		}
		.onChange(of: liveAvailable) { _, available in
			if !available, mode == .draw { selectMode(.sketch) }
		}
		.onDisappear {
			if mode == .draw { cancelDraw() }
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

	private var editorTools: some View {
		ViewThatFits(in: .horizontal) {
			HStack(alignment: .top, spacing: 8) {
				fillControls.disabled(!canEdit)
				moveControls.disabled(!canEdit)
				modeControls
				actionControls
			}
			VStack(spacing: 6) {
				HStack(alignment: .top, spacing: 8) {
					fillControls.disabled(!canEdit)
					modeControls
					actionControls
				}
				moveControls.disabled(!canEdit)
			}
		}
		.controlSize(.small)
	}

	private var fillControls: some View {
		Grid(horizontalSpacing: 4, verticalSpacing: 4) {
			GridRow {
				toolButton("Clear", icon: "rectangle.dashed") { matrix.fill(.off) }
				toolButton("Fill", icon: "rectangle.fill") { matrix.fill(.on) }
			}
			GridRow {
				toolButton("Invert", icon: "circle.lefthalf.filled") { matrix.fill(.toggle) }
				toolButton("Random", icon: "dice") { matrix.fill(.random) }
			}
			GridRow {
				toolButton("Mirror horizontally", icon: "arrow.left.and.right") { matrix.flip(true, false) }
				toolButton("Mirror vertically", icon: "arrow.up.and.down") { matrix.flip(false, true) }
			}
		}
	}

	private var moveControls: some View {
		Grid(horizontalSpacing: 4, verticalSpacing: 4) {
			GridRow {
				shiftButton("Shift up and left", icon: "arrow.up.left", columns: -1, rows: -1)
				shiftButton("Shift up", icon: "arrow.up", columns: 0, rows: -1)
				shiftButton("Shift up and right", icon: "arrow.up.right", columns: 1, rows: -1)
			}
			GridRow {
				shiftButton("Shift left", icon: "arrow.left", columns: -1, rows: 0)
				wrapToggle
				shiftButton("Shift right", icon: "arrow.right", columns: 1, rows: 0)
			}
			GridRow {
				shiftButton("Shift down and left", icon: "arrow.down.left", columns: -1, rows: 1)
				shiftButton("Shift down", icon: "arrow.down", columns: 0, rows: 1)
				shiftButton("Shift down and right", icon: "arrow.down.right", columns: 1, rows: 1)
			}
		}
	}

	// This is a symbol image in the package asset catalog, not a system-name
	// lookup. It shares the native symbol sizing and foreground treatment.
	private var wrapIcon: Image {
		Image("matrix.wrap", bundle: .module)
			.renderingMode(.template)
	}

	private var wrapToggle: some View {
		#if os(tvOS)
		toolButton("Wrap", icon: wrapIcon, selected: wrap) { wrap.toggle() }
			.accessibilityValue(wrap ? Text("On") : Text("Off"))
		#else
		Toggle(isOn: $wrap) {
			toolLabel("Wrap", icon: wrapIcon)
		}
		.toggleStyle(.button)
		#if os(macOS)
		.help("Wrap")
		#endif
		#endif
	}

	private var modeControls: some View {
		Grid(horizontalSpacing: 4, verticalSpacing: 4) {
			GridRow {
				toolButton("Sketch", icon: "pencil", selected: mode == .sketch) {
					selectMode(.sketch)
				}
			}
			if draw != nil {
				GridRow {
					toolButton("Draw", icon: "pencil.tip", selected: mode == .draw) {
						selectMode(.draw)
					}
					.disabled(!liveAvailable)
				}
			}
			#if !os(tvOS) && !os(watchOS)
			GridRow {
				toolButton("Move", icon: "arrow.up.and.down.and.arrow.left.and.right", selected: mode == .move) {
					selectMode(.move)
				}
			}
			#endif
		}
	}

	private var actionControls: some View {
		Grid(horizontalSpacing: 4, verticalSpacing: 4) {
			#if !os(tvOS) && !os(watchOS)
			GridRow {
				toolButton("Share", icon: "square.and.arrow.up") { exporting = true }
			}
			#endif
			if let refresh {
				GridRow {
					toolButton("Refresh", icon: "arrow.clockwise") { refresh() }
						.disabled(!canRefresh)
				}
			}
			if let apply {
				GridRow {
					toolButton("Apply", icon: "checkmark", highlighted: highlightApply) { apply() }
						.accessibilityValue(highlightApply ? Text("Changes pending") : Text(""))
						.disabled(!canApply)
				}
			}
		}
	}

	private func toolLabel(_ title: LocalizedStringKey, icon: Image) -> some View {
		Label {
			Text(title)
		} icon: {
			icon
				.frame(width: 24, height: 24)
		}
		.labelStyle(.iconOnly)
	}

	private func toolButton(
		_ title: LocalizedStringKey,
		icon: String,
		selected: Bool = false,
		highlighted: Bool = false,
		action: @escaping @MainActor () -> Void
	) -> some View {
		toolButton(title, icon: Image(systemName: icon), selected: selected, highlighted: highlighted, action: action)
	}

	private func toolButton(
		_ title: LocalizedStringKey,
		icon: Image,
		selected: Bool = false,
		highlighted: Bool = false,
		action: @escaping @MainActor () -> Void
	) -> some View {
		let button = Button(action: action) {
			toolLabel(title, icon: icon)
		}
		return Group {
			if selected {
				button.buttonStyle(.borderedProminent)
					.accessibilityAddTraits(.isSelected)
			} else if highlighted {
				button.buttonStyle(.borderedProminent)
			} else {
				button.buttonStyle(.bordered)
			}
		}
		#if os(macOS)
		.help(Text(title))
		#endif
	}

	private func shiftButton(
		_ title: LocalizedStringKey,
		icon: String,
		columns: Int,
		rows: Int
	) -> some View {
		toolButton(title, icon: icon) {
			var frame = matrix
			frame.move(columns: columns, rows: rows, wrap: wrap)
			if frame != matrix { matrix = frame }
		}
	}
}

#if !os(tvOS) && !os(watchOS)
/// Transfer the exact native-size BMP bytes instead of a rendered or scaled image.
private struct ArduinoMatrixBMPShare: Transferable {
	let data: Data

	static var transferRepresentation: some TransferRepresentation {
		DataRepresentation(exportedContentType: .bmp) { item in item.data }
			.suggestedFileName("matrix.bmp")
	}
}

@MainActor
private struct ArduinoMatrixExportView: View {
	private enum Format: String, CaseIterable, Identifiable {
		case bmp = "BMP"
		case asciiArt = "ASCII art"
		case cpp = "C++"
		case swift = "Swift"
		case json = "JSON"

		var id: String { rawValue }
		var usesIdentifier: Bool { self == .cpp || self == .swift || self == .json }
	}

	let frame: ArduinoR4Matrix
	@State private var name = "matrix"
	@State private var format: Format = .bmp
	@Environment(\.dismiss) private var dismiss

	private var exported: String {
		let identifier = name.sanitizeCVariableName
		switch format {
		case .bmp: return ""
		case .asciiArt: return frame.exportASCIIArt()
		case .cpp: return frame.exportCPP(name: identifier)
		case .swift: return frame.exportSwift(name: identifier)
		case .json: return frame.exportJSON(name: identifier)
		}
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Export matrix").font(.headline)
			Picker("Format", selection: $format) {
				ForEach(Format.allCases) { value in
					Text(value.rawValue).tag(value)
				}
			}
			.pickerStyle(.segmented)
			.labelsHidden()
			if format.usesIdentifier {
				TextField("Variable name", text: $name)
					.autocorrectionDisabled()
			}
			if format == .bmp {
				bitmapPreview
			} else {
				ScrollView {
					Text(verbatim: exported)
						.font(.system(.body, design: .monospaced))
						.textSelection(.enabled)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.frame(minHeight: 100)
			}
			HStack {
				Button("Done") { dismiss() }
				Spacer()
				if format == .bmp {
					ShareLink(
						item: ArduinoMatrixBMPShare(data: frame.exportBMP()),
						preview: SharePreview("matrix.bmp")
					)
				} else {
					ShareLink(item: exported)
				}
			}
		}
		.padding(12)
		#if os(macOS)
		.frame(minWidth: 360, idealWidth: 480, minHeight: 240, idealHeight: 300)
		#endif
	}

	private var bitmapPreview: some View {
		let frame = frame
		return Canvas { context, size in
			let side = min(size.width / CGFloat(frame.columns), size.height / CGFloat(frame.rows))
			let width = CGFloat(frame.columns) * side
			let height = CGFloat(frame.rows) * side
			let origin = CGPoint(x: (size.width - width) / 2, y: (size.height - height) / 2)
			context.fill(Path(CGRect(origin: origin, size: CGSize(width: width, height: height))), with: .color(.black))
			for row in 0..<frame.rows {
				for column in 0..<frame.columns where frame[row, column] {
					let pixel = CGRect(
						x: origin.x + CGFloat(column) * side,
						y: origin.y + CGFloat(row) * side,
						width: side,
						height: side
					)
					context.fill(Path(pixel), with: .color(.white))
				}
			}
		}
		.aspectRatio(CGFloat(frame.columns) / CGFloat(frame.rows), contentMode: .fit)
		.frame(maxHeight: 160)
		.frame(maxWidth: .infinity)
		.accessibilityLabel("Monochrome bitmap, \(frame.columns) by \(frame.rows) pixels")
	}
}
#endif
