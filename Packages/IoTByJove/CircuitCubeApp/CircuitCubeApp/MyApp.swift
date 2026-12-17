import SwiftUI

@main
struct CircuitCubeApp: App {
	var body: some Scene {
		#if os(macOS)
		Window("Circuit Cube", id: "cube") {
			ContentView().frame(minWidth: 340, minHeight: 400)
		}
		.defaultSize(width: 440, height: 580)
		#else
		WindowGroup { ContentView() }
		#endif
	}
}
