import SwiftUI

@main
struct IoTExplorerApp: App {
	var body: some Scene {
		#if os(macOS)
		Window("IoT Explorer", id: "devices") {
			ContentView().frame(minWidth: 340, minHeight: 400)
		}
		.defaultSize(width: 860, height: 700)
		.commands { InspectorCommands() }
		#else
		WindowGroup { ContentView() }
		#endif
	}
}
