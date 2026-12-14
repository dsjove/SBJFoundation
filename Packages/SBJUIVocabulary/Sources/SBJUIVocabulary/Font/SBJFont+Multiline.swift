#if !os(watchOS) && !os(tvOS)
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension SBJFont {
    @MainActor static var sbjMultilineBody: SBJFont {
#if canImport(UIKit)
        .preferredFont(forTextStyle: .body)
#else
        .systemFont(ofSize: NSFont.systemFontSize)
#endif
    }

    @MainActor var sbjMultilineLineHeight: CGFloat {
#if canImport(UIKit)
        lineHeight
#else
        NSLayoutManager().defaultLineHeight(for: self)
#endif
    }
}
#endif
