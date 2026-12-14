import SwiftUI

private struct SBJMultilineFieldModifier: ViewModifier {
    var isFocused: FocusState<Bool>.Binding
    let minHeight: CGFloat

    func body(content: Content) -> some View {
        content
            .focused(isFocused)
#if !os(watchOS) && !os(tvOS)
            .scrollContentBackground(.hidden)
#endif
            .sbjMultilineFieldChrome(focused: isFocused.wrappedValue, minHeight: minHeight)
    }
}

public extension View {
    func sbjMultilineField(
        isFocused: FocusState<Bool>.Binding,
        minHeight: CGFloat = 84
    ) -> some View {
        modifier(SBJMultilineFieldModifier(isFocused: isFocused, minHeight: minHeight))
    }
}

// Shared geometry for compact and expanding multiline fields. The editor owns
// its visible height; the surrounding chrome does not constrain the draft.
extension View {
    func sbjMultilineFieldChrome(focused: Bool, minHeight: CGFloat?) -> some View {
        padding(.horizontal, 7)
            .padding(.vertical, 6)
            .frame(minHeight: minHeight)
            .sbjFieldChrome(focused ? .focused : .standard)
    }
}
