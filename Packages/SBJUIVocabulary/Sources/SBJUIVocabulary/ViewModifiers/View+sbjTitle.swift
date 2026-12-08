#if os(macOS) || os(iOS) || os(visionOS)
import SwiftUI
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

private struct SBJWindowTitleHostKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    /// Whether the presentation owns native window chrome.
    var sbjWindowTitleHost: Bool {
        get { self[SBJWindowTitleHostKey.self] }
        set { self[SBJWindowTitleHostKey.self] = newValue }
    }
}

public extension View {
    /// Mark the root of a dedicated window. Do not mark a sheet that merely
    /// shares its presenting window. Descendants can use the same title API.
    func sbjWindowTitleHost(_ enabled: Bool = true) -> some View {
        environment(\.sbjWindowTitleHost, enabled)
    }

    /// Use the native window title where available, otherwise the enclosing
    /// NavigationStack's title. The bar background is independent of the content.
    /// On iOS/visionOS, the fallback requires a NavigationStack.
    func sbjTitle(_ title: String?) -> some View {
        modifier(SBJTitleModifier(title: title))
    }
}

private struct SBJTitleModifier: ViewModifier {
    let title: String?
    @Environment(\.sbjWindowTitleHost) private var windowHost

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(macOS)
        // SwiftUI routes navigationTitle to the native window toolbar on macOS.
        content
            .navigationTitle(title ?? "")
            .toolbarBackground(Color(nsColor: .windowBackgroundColor), for: .windowToolbar)
            .toolbarBackground(.visible, for: .windowToolbar)
        #elseif targetEnvironment(macCatalyst)
        if windowHost {
            // Do not add a navigation title as well as the native window title.
            content
                .background(SBJCatalystWindowTitle(title: title))
                .toolbarBackground(Color(uiColor: .systemBackground), for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        } else {
            navigationTitle(content)
        }
        #elseif os(iOS)
        navigationTitle(content)
        #else
        content
            .navigationTitle(title ?? "")
            .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    #if os(iOS)
    private func navigationTitle(_ content: Content) -> some View {
        content
            .navigationTitle(title ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color(uiColor: .systemBackground), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
    #endif
}

#if targetEnvironment(macCatalyst)
/// Use the scene belonging to this view, never the application's key window.
private struct SBJCatalystWindowTitle: UIViewRepresentable {
    let title: String?

    func makeUIView(context: Context) -> AttachmentView {
        let view = AttachmentView()
        view.isUserInteractionEnabled = false
        view.title = title
        return view
    }

    func updateUIView(_ view: AttachmentView, context: Context) {
        view.title = title
        view.applyTitle()
    }

    static func dismantleUIView(_ view: AttachmentView, coordinator: ()) {
        view.restoreTitle()
    }

    final class AttachmentView: UIView {
        var title: String?
        private weak var attachedScene: UIWindowScene?
        private var previousTitle: String?
        private var previousVisibility: UITitlebarTitleVisibility?
        private var appliedTitle: String?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            applyTitle()
        }

        func applyTitle() {
            let scene = window?.windowScene
            if attachedScene !== scene {
                restoreTitle()
            }
            guard let scene, let title, let titlebar = scene.titlebar else {
                restoreTitle()
                return
            }
            if attachedScene == nil {
                attachedScene = scene
                previousTitle = scene.title
                previousVisibility = titlebar.titleVisibility
            }
            scene.title = title
            titlebar.titleVisibility = .visible
            appliedTitle = title
        }

        func restoreTitle() {
            if let scene = attachedScene, scene.title == appliedTitle {
                scene.title = previousTitle
                if let previousVisibility {
                    scene.titlebar?.titleVisibility = previousVisibility
                }
            }
            attachedScene = nil
            previousTitle = nil
            previousVisibility = nil
            appliedTitle = nil
        }
    }
}
#endif
#endif
