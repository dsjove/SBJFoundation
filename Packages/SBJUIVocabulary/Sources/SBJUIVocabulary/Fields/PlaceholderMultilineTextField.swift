#if !os(watchOS) && !os(tvOS)
import SwiftUI
import SBJLocalization
import SBJStructure //SBJStringPresentationValue
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// A compact multiline text field that can promote input into a sheet when more
/// room is useful. Inline and sheet presentations use the same field chrome.
public struct PlaceholderMultilineTextField<Placeholder: View>: View {
    @Binding var text: String
    let placeholder: Placeholder
    let numberOfLines: Int
    let presentation: SBJStringPresentationValue
    let requestInitialFocus: (@MainActor () -> Bool)?

    private let compact: Bool
    private let isTextEditable: Bool
    private let canExpand: Bool
    private let focusRequest: Int
    private let onSubmit: (() -> Void)?
    private let sheetAccessories: @MainActor () -> AnyView
    private let onSheetDismiss: () -> Void
    @State private var nativeFocusRequest = 0
    @State private var nativeIsFocused = false
    @State private var showSheet = false
    @FocusState private var isFocused: Bool
    @FocusState private var sheetIsFocused: Bool

    public init(
        @ViewBuilder _ placeholder: () -> Placeholder,
        text: Binding<String>,
        numberOfLines: Int = 3,
        presentation: SBJStringPresentationValue = .init(style: .sheetEdit),
        requestInitialFocus: (@MainActor () -> Bool)? = nil
    ) {
        self._text = text
        self.numberOfLines = numberOfLines
        self.presentation = presentation
        self.requestInitialFocus = requestInitialFocus
        self.placeholder = placeholder()
        self.compact = false
        self.isTextEditable = true
        self.canExpand = true
        self.focusRequest = 0
        self.onSubmit = nil
        self.sheetAccessories = { AnyView(EmptyView()) }
        self.onSheetDismiss = {}
    }

    public init(
        _ placeholder: String,
        text: Binding<String>,
        numberOfLines: Int = 3,
        presentation: SBJStringPresentationValue = .init(style: .sheetEdit),
        requestInitialFocus: (@MainActor () -> Bool)? = nil
    ) where Placeholder == Text {
        self._text = text
        self.numberOfLines = numberOfLines
        self.presentation = presentation
        self.requestInitialFocus = requestInitialFocus
        self.placeholder = Text(placeholder)
        self.compact = false
        self.isTextEditable = true
        self.canExpand = true
        self.focusRequest = 0
        self.onSubmit = nil
        self.sheetAccessories = { AnyView(EmptyView()) }
        self.onSheetDismiss = {}
    }

    /// Fixed visible line count, with independent editing and sheet availability.
    /// The accessory builder supplies leading sheet toolbar actions and owns their enabled state.
    public init<Accessories: View>(
        @ViewBuilder _ placeholder: () -> Placeholder,
        text: Binding<String>,
        visibleLines: Int,
        presentation: SBJStringPresentationValue = .init(style: .sheetEdit),
        isTextEditable: Bool = true,
        canExpand: Bool = true,
        focusRequest: Int = 0,
        requestInitialFocus: (@MainActor () -> Bool)? = nil,
        onSubmit: (() -> Void)? = nil,
        onSheetDismiss: @escaping () -> Void = {},
        @ViewBuilder sheetAccessories: @escaping @MainActor () -> Accessories = { EmptyView() }
    ) {
        self._text = text
        self.placeholder = placeholder()
        self.numberOfLines = visibleLines
        self.presentation = presentation
        self.requestInitialFocus = requestInitialFocus
        self.compact = true
        self.isTextEditable = isTextEditable
        self.canExpand = canExpand
        self.focusRequest = focusRequest
        self.onSubmit = onSubmit
        self.onSheetDismiss = onSheetDismiss
        self.sheetAccessories = { AnyView(sheetAccessories()) }
    }

    public var body: some View {
        Group {
            if compact { compactField }
            else { legacyField }
        }
        .onAppear {
            if requestInitialFocus?() == true { requestFocus() }
        }
        .onChange(of: focusRequest) { _, _ in requestFocus() }
        .sheet(isPresented: $showSheet, onDismiss: onSheetDismiss) {
            NavigationStack {
                VStack(spacing: 8) {
                    TextEditor(text: $text)
                        .sbjMultilineField(isFocused: $sheetIsFocused, minHeight: 220)
                        .sbjTextInput(presentation)
                        .disabled(!isTextEditable)
                }
                .padding()
                .sbjInlineNavigationTitle()
                .toolbar {
                    ToolbarItemGroup(placement: .cancellationAction) {
                        if compact { sheetAccessories() }
                    }
                    ToolbarItem(placement: .principal) { placeholder }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(SBJCommonNomenclature.done.title) { showSheet = false }
                    }
                }
                .onAppear { if isTextEditable { sheetIsFocused = true } }
            }
        }
    }

    private func requestFocus() {
        guard isTextEditable else { return }
        if showSheet { sheetIsFocused = true }
        else if compact { nativeFocusRequest += 1 }
        else { isFocused = true }
    }

    private var compactField: some View {
        HStack(alignment: .center, spacing: 4) {
            ZStack(alignment: .topLeading) {
                SBJNativeMultilineEditor(draft: $text, focused: $nativeIsFocused, focusRequest: nativeFocusRequest,
                                         presentation: presentation, send: onSubmit,
                                         showsVerticalScrollIndicator: numberOfLines > 1)
                    .frame(maxWidth: .infinity)
                    .frame(height: compactEditorHeight)
                    .disabled(!isTextEditable)
                if text.isEmpty {
                    placeholder
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .allowsHitTesting(false)
                        .foregroundStyle(.secondary)
                }
            }
            SBJSymbolButton(SBJCommonNomenclature.editInSheet) { showSheet = true }
                .disabled(!canExpand)
        }
        .sbjMultilineFieldChrome(focused: nativeIsFocused && isTextEditable, minHeight: nil)
    }

    private var compactEditorHeight: CGFloat {
        ceil(SBJFont.sbjMultilineBody.sbjMultilineLineHeight * CGFloat(max(1, numberOfLines))) + 10
    }

    private var legacyField: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .sbjMultilineField(isFocused: $isFocused, minHeight: estimatedHeight)
                .sbjTextInput(presentation)
                .padding(.trailing, 32)

            if text.isEmpty {
                placeholder
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                    .allowsHitTesting(false)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Spacer()
                SBJSymbolButton(SBJCommonNomenclature.editInSheet) {
                    showSheet = true
                }
                .padding(.trailing, 8)
                .padding(.top, 8)
            }
        }
    }

    private var estimatedHeight: CGFloat {
#if canImport(UIKit)
        let lineHeight = UIFont.preferredFont(forTextStyle: .body).lineHeight
#elseif canImport(AppKit)
        let lineHeight = NSFont.systemFont(ofSize: NSFont.systemFontSize).boundingRectForFont.height
#else
        let lineHeight: CGFloat = 20
#endif
        return lineHeight * CGFloat(max(1, numberOfLines)) + 16
    }
}
#endif
