import SwiftUI
import SBJStructure

@MainActor
public struct DockingStatusView: View {
	private let docking: DockingFeedback

	public init(docking: DockingFeedback) { self.docking = docking }

	public var body: some View {
		LabeledContent {
			Text(docking.state?.sbjCasePrimaryName ?? "Unknown")
		} label: {
			Text(DockingFeedback.stateNomenclature.title).bold()
		}
	}
}
