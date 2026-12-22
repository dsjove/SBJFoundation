#if !os(watchOS) && !os(tvOS)
import SwiftUI
import Testing
import SBJUIVocabulary

/// Exercise the public consumer signatures without relying on internal state.
@Suite @MainActor
struct PlaceholderMultilineTextFieldAPITests {
    @Test func existingAndCompactInitializersRemainComposable() {
        let text = Binding.constant("First line\nSecond line")
        let legacyText: PlaceholderMultilineTextField<Text> =
            .init("Notes", text: text, numberOfLines: 3, requestInitialFocus: { false })
        let legacyBuilder: PlaceholderMultilineTextField<Text> =
            .init({ Text("Notes") }, text: text)
        let compact: PlaceholderMultilineTextField<Text> =
            .init({ Text("Notes") }, text: text, visibleLines: 1)
        let withAccessories: PlaceholderMultilineTextField<Text> =
            .init({ Text("Notes") }, text: text, visibleLines: 2, onSubmit: {}, sheetAccessories: {
                Button("Example", action: {})
            })
        // Type-check composition as a consumer, not the view's internal properties.
        _ = VStack {
            legacyText
            legacyBuilder
            compact
            withAccessories
        }
    }
}
#endif
