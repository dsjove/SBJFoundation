#if os(macOS) || os(iOS) || os(visionOS)
import SwiftUI
import Observation
import AVFoundation
import AVKit
import CoreImage
import SBJLocalization
import SBJStructure
import SBJFileResources
import SBJUIVocabulary
import UniformTypeIdentifiers
import ImageIO
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Thread-safe settings snapshot for AVFoundation's asynchronous render callback.
private final class PlaybackEnhancementBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = PhotoColorAdjustments()
    func set(_ next: PhotoColorAdjustments) {
        lock.lock(); defer { lock.unlock() }
        value = next
    }
    func get() -> PhotoColorAdjustments {
        lock.lock(); defer { lock.unlock() }
        return value
    }
}

/// Shared AVPlayer engine; only the compact controls are custom.
@MainActor
@Observable
final class MoviePlayback {
    let player: AVPlayer
    var seconds: Double = 0
    var duration: Double = 0
    var isPlaying = false
    var volume: Double = 1
    private var observer: Any?
    private var ending: NSObjectProtocol?
    private var durationTask: Task<Void, Never>?
    private let enhancementBox = PlaybackEnhancementBox()
    private var hasEnhancementComposition = false

    /// Leave AVPlayer on its native decoding/rendering path when no filters
    /// are active. Attach a Core Image composition only while required.
    func updateEnhancements(_ changes: PhotoColorAdjustments, enabled: Bool) {
        let settings = enabled ? changes : PhotoColorAdjustments()
        enhancementBox.set(settings)
        guard let item = player.currentItem else { return }
        let needsProcessing = !settings.isNeutral
        guard needsProcessing != hasEnhancementComposition else { return }
        if needsProcessing {
            let box = enhancementBox
            item.videoComposition = AVVideoComposition(
                asset: item.asset,
                applyingCIFiltersWithHandler: { request in
                    let settings = box.get()
                    let filtered = settings.applying(to: request.sourceImage)
                    request.finish(
                        with: filtered.cropped(to: request.sourceImage.extent),
                        context: nil
                    )
                }
            )
        } else {
            item.videoComposition = nil
        }
        hasEnhancementComposition = needsProcessing
    }

    init(url: URL) {
        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        player = AVPlayer(playerItem: item)
        observer = player.addPeriodicTimeObserver(
            forInterval: CMTime(value: 1, timescale: 30), queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                self?.seconds = max(0, time.seconds.isFinite ? time.seconds : 0)
            }
        }
        if let item = player.currentItem {
            ending = NotificationCenter.default.addObserver(
                forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.isPlaying = false }
            }
        }
        durationTask = Task { [weak self] in
            guard let self, let item = self.player.currentItem,
                  let duration = try? await item.asset.load(.duration),
                  !Task.isCancelled else { return }
            let result = duration.seconds
            self.duration = result.isFinite && result > 0 ? result : 0
        }
    }

    /// Explicit cleanup on the main actor, since deinit isn't actor-isolated.
    func stopObserving() {
        durationTask?.cancel()
        durationTask = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        if let observer {
            player.removeTimeObserver(observer)
            self.observer = nil
        }
        if let ending {
            NotificationCenter.default.removeObserver(ending)
            self.ending = nil
        }
    }

    func toggle() {
        if isPlaying { player.pause() } else { player.play() }
        isPlaying.toggle()
    }
    func pause() { player.pause(); isPlaying = false }
    func seek(_ position: Double) {
        guard position.isFinite else { return }
        let bounded = min(max(0, position), duration > 0 ? duration : position)
        seconds = bounded
        player.seek(to: CMTime(seconds: bounded, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }
    func step(_ count: Int) {
        pause()
        player.currentItem?.step(byCount: count)
    }
}

#if os(macOS)
private final class MovieScrollingPlayerView: AVPlayerView {
    var seekOnScroll: ((CGFloat) -> Void)?

    override func scrollWheel(with event: NSEvent) {
        let delta = abs(event.scrollingDeltaX) > abs(event.scrollingDeltaY)
            ? event.scrollingDeltaX : event.scrollingDeltaY
        if delta != 0 { seekOnScroll?(delta) }
        else { super.scrollWheel(with: event) }
    }
}

private struct NativeVideoSurface: NSViewRepresentable {
    let playback: MoviePlayback
    func makeNSView(context: Context) -> MovieScrollingPlayerView {
        let view = MovieScrollingPlayerView()
        view.seekOnScroll = { [weak playback] delta in
            guard let playback else { return }
            playback.seek(playback.seconds + -Double(delta) * 0.025)
        }
        view.player = playback.player
        view.controlsStyle = .none
        view.videoGravity = .resizeAspect
        return view
    }
    func updateNSView(_ view: MovieScrollingPlayerView, context: Context) {
        if view.player !== playback.player { view.player = playback.player }
    }
    static func dismantleNSView(_ view: MovieScrollingPlayerView, coordinator: ()) {
        view.seekOnScroll = nil
        view.player = nil
    }
}
#else
private struct NativeVideoSurface: UIViewControllerRepresentable {
    let playback: MoviePlayback

    #if targetEnvironment(macCatalyst)
    @MainActor final class Coordinator: NSObject {
        weak var playback: MoviePlayback?
        private var previousTranslation: CGPoint = .zero

        @objc func scrolled(_ gesture: UIPanGestureRecognizer) {
            guard let playback else { return }
            switch gesture.state {
            case .began:
                previousTranslation = gesture.translation(in: gesture.view)
            case .changed:
                let current = gesture.translation(in: gesture.view)
                let dx = current.x - previousTranslation.x
                let dy = current.y - previousTranslation.y
                previousTranslation = current
                let amount = abs(dx) > abs(dy) ? dx : dy
                playback.seek(playback.seconds + -Double(amount) * 0.025)
            case .ended, .cancelled, .failed:
                previousTranslation = .zero
            default: break
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        let result = Coordinator()
        result.playback = playback
        return result
    }
    #endif

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = playback.player
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        #if targetEnvironment(macCatalyst)
        // Match only indirect trackpad scrolls. Do not steal direct touch pans
        // from AVKit or its accessibility/playback handling.
        let scroll = UIPanGestureRecognizer(target: context.coordinator,
                                             action: #selector(Coordinator.scrolled(_:)))
        scroll.allowedScrollTypesMask = .continuous
        scroll.allowedTouchTypes = []
        controller.view.addGestureRecognizer(scroll)
        #endif
        return controller
    }
    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== playback.player { controller.player = playback.player }

    }
    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player = nil
    }
}
#endif

public enum MoviePosterMode: Sendable, Equatable {
    case none
    case frameSelection
    case embeddedArtwork
}

public struct MovieViewerOptions: Sendable, Equatable {
    public var posterMode: MoviePosterMode
    public var allowsColorAdjustments: Bool
    public var allowsImageTools: Bool
    public var initialGeometry: PhotoEditGeometry?
    public var initialColor: PhotoColorAdjustments?

    public init(posterMode: MoviePosterMode = .embeddedArtwork,
                allowsColorAdjustments: Bool = true, allowsImageTools: Bool = true,
                initialGeometry: PhotoEditGeometry? = nil, initialColor: PhotoColorAdjustments? = nil) {
        self.posterMode = posterMode
        self.allowsColorAdjustments = allowsColorAdjustments
        self.allowsImageTools = allowsImageTools
        self.initialGeometry = initialGeometry
        self.initialColor = initialColor
    }
}

/// Explicitly distinguishes sidecar timestamp operations from embedded-artwork edits.
/// In particular, clearing a timestamp must never clear embedded artwork.
public enum MoviePosterAction {
    case selectFrame(time: TimeInterval, image: CGImage, geometry: PhotoEditGeometry? = nil, color: PhotoColorAdjustments? = nil)
    case clearFrame
    case embedArtwork(CGImage)
    case clearArtwork
}

/// Return false if the application already persisted the action.
/// Return true to let the viewer persist an embedded-artwork modification.
public typealias MoviePosterHandler = @MainActor (MoviePosterAction) async throws -> Bool

struct MovieViewer: View {
    let title: String
    let url: URL
    let initialTime: TimeInterval?
    let options: MovieViewerOptions
    var setPosterHandler: MoviePosterHandler? = nil
    @State private var playback: MoviePlayback
    @State private var working = false
    @State private var posterHasContent: Bool? = nil
    @State private var posterThumbnail: CGImage?
    private let posterThumbnailSize = CGSize(width: 144, height: 96)
    @State private var posterSaveTask: Task<Void, Error>?

    @State private var savedTime: TimeInterval?
    @State private var savedGeometry: PhotoEditGeometry?
    @State private var savedColor: PhotoColorAdjustments?
    @FocusState private var playbackKeyboardFocused: Bool
    @State private var inspectedFrame: CGImage?
    private var posterEditOptions: PhotoEditorOptions {
        var result = PhotoEditorOptions.default
        result.allowsMarkup = false
        return result
    }
    @State private var enhancements = PhotoColorAdjustments()
    @State private var enhancementsEnabled = true
    @State private var showingEnhancements = false
    // AVPlayer does not promise to redraw an already paused frame when only
    // its video-composition filter parameters change. Render that frame here.
    @State private var pausedSourceFrame: CGImage?
    @State private var pausedPreviewFrame: CGImage?
    @State private var pausedFrameTask: Task<Void, Never>?
    @State private var pausedFrameTime: Double?
    private let pausedFrameContext = CIContext()
    @State private var errorMessage: String?
    @State private var enhancementApplyTask: Task<Void, Never>?
    @State private var enhancementThrottleActive = false
    @State private var pendingEnhancementState: EnhancementState?
    private let enhancementThrottleInterval: Duration = .milliseconds(80)
    var onClose: (() -> Void)? = nil
    var onFullScreen: (() -> Void)? = nil

    init(title: String, url: URL, initialTime: TimeInterval? = nil,
         options: MovieViewerOptions = .init(),
         onClose: (() -> Void)? = nil, onFullScreen: (() -> Void)? = nil,
         setPoster: MoviePosterHandler? = nil) {
        self.title = title
        self.url = url
        self.initialTime = initialTime
        self.options = options
        self.setPosterHandler = setPoster
        self.onClose = onClose
        self.onFullScreen = onFullScreen
        _playback = State(initialValue: MoviePlayback(url: url))
        _savedTime = State(initialValue: options.posterMode == .frameSelection ? initialTime : nil)
        _savedGeometry = State(initialValue: options.initialGeometry)
        _savedColor = State(initialValue: options.initialColor)
    }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var fullscreen = false
    #if os(macOS)
    @State private var hostingWindow: NSWindow?
    #endif
    @Environment(\.dismiss) private var dismiss
    @Environment(\.sbjWindowTitleHost) private var windowTitleHost

    private var compact: Bool {
        #if os(macOS)
        false
        #else
        horizontalSizeClass == .compact
        #endif
    }


    private struct EnhancementState: Equatable {
        let adjustments: PhotoColorAdjustments
        let isEnabled: Bool
    }

    private func applyEnhancementState(_ state: EnhancementState) {
        playback.updateEnhancements(state.adjustments, enabled: state.isEnabled)
        refreshPausedFrame()
        redrawPausedFrame()
    }

    /// Leading + trailing throttle: the first slider change applies
    /// immediately, later changes within the window are coalesced to the
    /// latest value, and the final value is always delivered.
    private func scheduleEnhancementApply() {
        let current = EnhancementState(
            adjustments: enhancements,
            isEnabled: enhancementsEnabled
        )

        guard enhancementThrottleActive else {
            enhancementThrottleActive = true
            pendingEnhancementState = nil
            applyEnhancementState(current)
            enhancementApplyTask?.cancel()
            enhancementApplyTask = Task { @MainActor in
                while !Task.isCancelled {
                    try? await Task.sleep(for: enhancementThrottleInterval)
                    guard !Task.isCancelled else { break }
                    if let pendingEnhancementState {
                        let pending = pendingEnhancementState
                        self.pendingEnhancementState = nil
                        applyEnhancementState(pending)
                    } else {
                        enhancementThrottleActive = false
                        enhancementApplyTask = nil
                        break
                    }
                }
            }
            return
        }

        pendingEnhancementState = current
    }

    private func stopEnhancementApplyTask() {
        enhancementApplyTask?.cancel()
        enhancementApplyTask = nil
        enhancementThrottleActive = false
        pendingEnhancementState = nil
    }

    private var videoSurface: some View {
        ZStack {
            NativeVideoSurface(playback: playback)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !playback.isPlaying, enhancementsEnabled,
               !enhancements.isNeutral, let pausedPreviewFrame {
                Image(decorative: pausedPreviewFrame, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
        }
        // AVKit and the still-frame overlay both preserve the source aspect.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Fetch only when the selected frame changes; slider changes reuse the
    /// cached source CGImage and immediately redraw it with the new recipe.
    private func refreshPausedFrame() {
        guard !playback.isPlaying, enhancementsEnabled,
              !enhancements.isNeutral else {
            pausedFrameTask?.cancel()
            pausedFrameTask = nil
            pausedSourceFrame = nil
            pausedPreviewFrame = nil
            pausedFrameTime = nil
            return
        }
        let time = playback.seconds
        guard time.isFinite, time >= 0 else { return }
        if let previous = pausedFrameTime, abs(previous - time) < 0.005,
           pausedSourceFrame != nil { return }
        pausedFrameTask?.cancel()
        pausedFrameTime = time
        pausedSourceFrame = nil
        pausedPreviewFrame = nil
        pausedFrameTask = Task { @MainActor in
            // Limit decoding to display resolution. The saved poster still
            // uses the original full-resolution frame-generation path.
            let frame = try? await getPosterFrame(from: url, at: time,
                                             fitting: CGSize(width: 1920, height: 1080))
            guard !Task.isCancelled, !playback.isPlaying,
                  abs(playback.seconds - time) < 0.05 else { return }
            pausedSourceFrame = frame
            redrawPausedFrame()
        }
    }

    private func redrawPausedFrame() {
        guard enhancementsEnabled, !enhancements.isNeutral else {
            pausedPreviewFrame = nil
            return
        }
        guard let pausedSourceFrame, !playback.isPlaying else { return }
        pausedPreviewFrame = enhancements.applying(
            to: pausedSourceFrame,
            context: pausedFrameContext
        ) ?? pausedSourceFrame
    }

    @State private var frameRepeatTask: Task<Void, Never>?
    @State private var activeFrameDirection: Int?

    private func stopFrameRepeat() {
        frameRepeatTask?.cancel()
        frameRepeatTask = nil
        activeFrameDirection = nil
    }

    private func beginFramePress(_ direction: Int) {
        guard activeFrameDirection == nil else { return }
        activeFrameDirection = direction
        playback.step(direction) // Immediately respond to a tap.
        frameRepeatTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { break }
                playback.step(direction)
            }
        }
    }

    private func frameButton(_ direction: Int, nomenclature: SBJNomenclature) -> some View {
        Button { playback.step(direction) } label: {
            Image(symbol: nomenclature.symbol!)
                .contentShape(Rectangle())
        }
        // High-priority zero-distance drag handles mouse/touch hold. The Button
        // action remains available for keyboard and accessibility activation.
        .highPriorityGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in beginFramePress(direction) }
                .onEnded { _ in stopFrameRepeat() }
        )
        .accessibility(nomenclature)
        .help(nomenclature.title)
    }

    private var playbackButtons: some View {
        HStack(spacing: 6) {
            frameButton(-1, nomenclature: SBJImageNomenclature.moviePreviousFrame)
            Button { playback.toggle() } label: {
                Image(symbol: (playback.isPlaying
                    ? SBJImageNomenclature.moviePause
                    : SBJImageNomenclature.moviePlay).symbol!)
            }
            .accessibility(playback.isPlaying
                ? SBJImageNomenclature.moviePause
                : SBJImageNomenclature.moviePlay)
            .help((playback.isPlaying
                ? SBJImageNomenclature.moviePause
                : SBJImageNomenclature.moviePlay).title)
            frameButton(1, nomenclature: SBJImageNomenclature.movieNextFrame)
        }
    }

    private var timeline: some View {
        SBJPrecisionSlider(value: Binding(
            get: { min(playback.seconds, max(playback.duration, 0.001)) },
            set: { playback.seek($0) }
        ), range: 0...max(playback.duration, 0.001))
    }

    private var posterMenuActions: [PhotoMenuAction] {
        guard URL.hasFinder, url.isFileURL else { return [] }
        return [PhotoMenuAction(id: "show-in-finder",
                                nomenclature: SBJFileNavigationNomenclature.showInFinder) {
            url.showInFinder(directory: nil)
        }]
    }

    private var remainingControls: some View {
        HStack(spacing: 7) {
            Image(systemName: "speaker.wave.2")
            SBJVolumeSlider(value: $playback.volume)
                .frame(width: compact ? 58 : 68)
                .onChange(of: playback.volume) { _, next in
                    playback.player.volume = Float(next)
                }
            if options.posterMode == .none {
                ShowInFinder(url: url)
            }
            if options.allowsColorAdjustments {
            Button {
                showingEnhancements.toggle()
            } label: {
                Label(SBJImageNomenclature.movieEnhancements)
            }
            .accessibility(SBJImageNomenclature.movieEnhancements)
                .labelStyle(.iconOnly)
                .popover(isPresented: $showingEnhancements) {
                    ImageEnhancementControls(
                        adjustments: $enhancements,
                        isEnabled: $enhancementsEnabled
                    )
                }
                .help(SBJImageNomenclature.movieEnhancements.title)
            }
            if options.posterMode == .none && options.allowsImageTools {
                Button {
                    Task { await inspectCurrentFrame() }
                } label: {
                    Label(SBJImageNomenclature.movieInspectFrame)
                }
                .accessibility(SBJImageNomenclature.movieInspectFrame)
                .labelStyle(.iconOnly)
                .help(SBJImageNomenclature.movieInspectFrame.title)
                .disabled(working)
            }
            if options.posterMode == .frameSelection {
                PhotoMenu(
                    source: .deferred(hasContent: savedTime != nil, load: {
                        guard let time = savedTime,
                              let frame = try await getPosterFrame(from: url, at: time) else { return nil }
                        return Self.posterResource(from: try renderPhotoEdits(frame, geometry: savedGeometry, color: savedColor))
                    }, save: { resource in
                        guard resource == nil else { throw castingPosterError("Unexpected flattened casting image.") }
                        try await clearCastingPoster()
                    }),
                    options: [.edits, .reading], viewerTitle: title,
                    editorOptions: posterEditOptions,
                    customActions: posterMenuActions,
                    editableImage: {
                        guard let time = savedTime else { return nil }
                        playback.pause()
                        return try await castingEditSession(at: time)
                    },
                    editableSources: [PhotoMenuEditableSource(id: "casting-current-frame", nomenclature: SBJImageNomenclature.movieCurrentFrame, systemImage: "film", load: {
                        let time = playback.seconds
                        playback.pause()
                        return try await castingEditSession(at: time)
                    })]
                ) {
                    posterMenuLabel
                }
                .disabled(working)
            }
            if options.posterMode == .embeddedArtwork {
                PhotoMenu(
                    source: .deferred(
                        hasContent: posterHasContent,
                        load: {
                            // The resource is the existing poster, not a temporary
                            // frame at the current playback position.
                            guard let image = try await getPosterFrame(from: url) else { return nil }
                            return Self.posterResource(from: image)
                        },
                        save: { resource in
                            if let resource {
                                try await savePosterFromMenu(resource)
                            } else {
                                try await clearPosterFromMenu()
                            }
                        }
                    ),
                    options: .all,
                    viewerTitle: title,
                    customActions: posterMenuActions,
                    additionalSources: [
                        PhotoMenuImportSource(
                            id: "movie-current-frame",
                            nomenclature: SBJImageNomenclature.movieCurrentFrame,
                            systemImage: "film",
                            load: {
                                // Capture the position when the menu action is chosen,
                                // not when the asynchronous frame extraction finishes.
                                let seconds = playback.seconds
                                playback.pause()
                                guard let image = try await getPosterFrame(from: url, at: seconds),
                                      let resource = Self.posterResource(from: image) else {
                                    throw NSError(
                                        domain: "SBJImaging.MovieViewer",
                                        code: 1,
                                        userInfo: [NSLocalizedDescriptionKey:
                                            "Could not extract the current movie frame."]
                                    )
                                }
                                return resource
                            }
                        )
                    ]
                ) {
                    posterMenuLabel
                }
                .help(SBJImageNomenclature.movieEmbeddedPhotoOptions.title)
                .disabled(working)
            }
        }
    }

    @ViewBuilder
    private var posterMenuLabel: some View {
        Group {
            if let posterThumbnail {
                Image(decorative: posterThumbnail, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            } else if options.posterMode == .frameSelection {
                _DefaultPhotoMenuLabel(isFilled: savedTime != nil)
            } else {
                Image(symbol: SBJImageNomenclature.movieEmbeddedPhotoOptions.symbol!)
            }
        }
        .accessibility(SBJImageNomenclature.movieEmbeddedPhotoOptions)
    }

    @MainActor
    private func loadPosterThumbnail() async {
        let image: CGImage?
        switch options.posterMode {
        case .none:
            image = nil
        case .embeddedArtwork:
            posterHasContent = (try? await hasPosterFrame(from: url)) ?? false
            if posterHasContent == true {
                image = try? await getPosterFrame(from: url, fitting: posterThumbnailSize)
            } else {
                image = nil
            }
        case .frameSelection:
            if let time = savedTime, time >= 0,
               let frame = try? await getPosterFrame(from: url, at: time) {
                image = try? renderPhotoEdits(frame, geometry: savedGeometry,
                                              color: savedColor, fitting: posterThumbnailSize)
            } else {
                image = nil
            }
        }
        guard !Task.isCancelled else { return }
        posterThumbnail = image
    }

    /// A read-only photo inspection path; no poster callback or file modification.
    @MainActor
    private func inspectCurrentFrame() async {
        guard !working else { return }
        playback.pause()
        working = true
        defer { working = false }
        guard let image = try? await getPosterFrame(from: url, at: playback.seconds) else {
            errorMessage = "Could not extract the selected movie frame."
            return
        }
        if options.allowsColorAdjustments && enhancementsEnabled && !enhancements.isNeutral {
            inspectedFrame = enhancements.applying(to: image, context: pausedFrameContext) ?? image
        } else {
            inspectedFrame = image
        }
    }

    /// Size the elapsed timestamp for the longest frame position in this movie.
    private var timeDisplayUnit: DurationUnit { DurationUnit(playback.duration) }

    private var currentTimeText: String {
        playback.seconds.timestampString(
            units: .milliseconds ... timeDisplayUnit,
            minimumWholeFields: timeDisplayUnit.timestampWholeFields,
            fractionalDigits: 3
        )
    }

    private var durationText: String {
        playback.duration.timestampString(
            units: .milliseconds ... timeDisplayUnit,
            minimumWholeFields: timeDisplayUnit.timestampWholeFields,
            fractionalDigits: 3
        )
    }

    private var hasNativeTitleBar: Bool {
        #if os(macOS) || targetEnvironment(macCatalyst)
        windowTitleHost && !fullscreen
        #else
        false
        #endif
    }

    private var transportControls: some View {
        HStack(spacing: 9) {
            if !hasNativeTitleBar {
                Button {
                    if fullscreen { fullscreen = false }
                    else if let onClose { onClose() }
                    else { dismiss() }
                } label: {
                    Image(symbol: SBJImageNomenclature.movieClose.symbol!)
                }
                .accessibility(SBJImageNomenclature.movieClose)
                if !fullscreen {
            Button {
                #if os(macOS)
                if let onFullScreen { onFullScreen() }
                else { hostingWindow?.toggleFullScreen(nil) }
                #else
                fullscreen = true
                #endif
            } label: { Image(symbol: SBJImageNomenclature.movieFullscreen.symbol!) }
            .accessibility(SBJImageNomenclature.movieFullscreen)
            .help(SBJImageNomenclature.movieFullscreen.title)
                }
            }
            playbackButtons
        }
    }

    private var cursorControl: some View {
        HStack(spacing: 7) {
            Text(currentTimeText)
                .monospacedDigit()
                .accessibilityLabel("Current time: \(currentTimeText)")
            timeline
            Text(durationText)
                .monospacedDigit()
                .accessibilityLabel("Duration: \(durationText)")
        }
    }

    private var controls: some View {
        Group {
            if compact {
                VStack(spacing: 4) {
                    HStack(spacing: 16) {
                        transportControls
                        cursorControl
                    }
                    remainingControls
                }
            } else {
                HStack(spacing: 16) {
                    transportControls
                    cursorControl
                    remainingControls
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(working)
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.black)
    }

    // Overlay only while performing work. The editor is a separate interaction,
    // so opening it must not leave a busy indicator obscuring its content.
    @ViewBuilder
    private var savingOverlay: some View {
        if working {
            // The native macOS progress indicator does not reliably honor .tint.
            // Force light appearance on an opaque light surface so it remains
            // legible over black, white, or high-contrast movie frames.
            ProgressView()
                .controlSize(.regular)
                .tint(.black)
                .environment(\.colorScheme, .light)
                .padding(20)
                .background(.white, in: RoundedRectangle(cornerRadius: 12))
                .shadow(color: .black.opacity(0.35), radius: 10, y: 3)
                .accessibility(SBJImageNomenclature.movieSavingPoster)
                .allowsHitTesting(false)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            videoSurface
                .allowsHitTesting(!working)
                .overlay { savingOverlay }
            controls
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(.black)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { Color.black }
        .sbjTitle(title)
        #if os(macOS) || targetEnvironment(macCatalyst)
        // The viewer itself receives Space when no control has keyboard focus.
        // Never capture typing while the poster editor or image inspector is open.
        .focusable()
        .focused($playbackKeyboardFocused)
        .onKeyPress(.space) {
            guard inspectedFrame == nil, !working else {
                return .ignored
            }
            playback.toggle()
            return .handled
        }
        .task { playbackKeyboardFocused = true }
        #endif
        .overlay {
            if let image = inspectedFrame {
                ZStack(alignment: .topTrailing) {
                    Color.black.ignoresSafeArea()
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Button("Close image", systemImage: "xmark") {
                        inspectedFrame = nil
                    }
                    .labelStyle(.iconOnly)
                    .padding(18)
                    .foregroundStyle(.white)
                }
                .zIndex(2)
            }
        }
        #if os(macOS)
        .background(MovieViewerWindowReader(window: $hostingWindow))
        #elseif targetEnvironment(macCatalyst)
        .background(CatalystMovieWindowGeometry())
        #endif
        .onChange(of: enhancements) { _, _ in
            scheduleEnhancementApply()
        }
        .onChange(of: enhancementsEnabled) { _, _ in
            scheduleEnhancementApply()
        }
        .onChange(of: playback.isPlaying) { _, _ in refreshPausedFrame() }
        .onChange(of: playback.seconds) { _, _ in
            if !playback.isPlaying { refreshPausedFrame() }
        }
        .task {
            if let initialTime { playback.seek(initialTime) }
            refreshPausedFrame()
        }
        .task(id: url) {
            await loadPosterThumbnail()
        }
        #if os(iOS) || os(visionOS)
        .fullScreenCover(isPresented: $fullscreen) {
            NavigationStack {
                VStack(spacing: 0) {
                    videoSurface
                        .allowsHitTesting(!working)
                        .overlay { savingOverlay }
                    controls
                }
                .background { Color.black }
                .sbjTitle(title)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Close Fullscreen", systemImage: "arrow.down.right.and.arrow.up.left") {
                            fullscreen = false
                        }
                        .labelStyle(.iconOnly)
                    }
                }
            }
        }
        #endif
        .onDisappear {
            if !fullscreen {
                stopFrameRepeat()
                stopEnhancementApplyTask()
                pausedFrameTask?.cancel()
                pausedFrameTask = nil
                pausedPreviewFrame = nil
                pausedSourceFrame = nil
                playback.stopObserving()
            }
        }
    }

    private struct CastingImageSession: PhotoMenuEditableImage {
        let resource: SBJResourceContent
        let edits: PhotoEditResult
        let commit: @MainActor (PhotoEditResult) async throws -> Void
        func save(_ edits: PhotoEditResult) async throws { try await commit(edits) }
    }

    private func castingPosterError(_ message: String) -> NSError {
        NSError(domain: "SBJImaging.MovieViewer", code: 7,
                userInfo: [NSLocalizedDescriptionKey: message])
    }

    @MainActor
    private func castingEditSession(at time: TimeInterval) async throws -> CastingImageSession {
        guard let frame = try await getPosterFrame(from: url, at: time),
              let resource = Self.posterResource(from: frame) else {
            throw castingPosterError("Could not extract the selected movie frame.")
        }
        let edits = PhotoEditResult(geometry: savedGeometry ?? PhotoEditGeometry(crop: .init(
            option: posterEditOptions.effectiveInitialCrop,
            sourceSize: CGSize(width: frame.width, height: frame.height))), color: savedColor ?? .init())
        return CastingImageSession(resource: resource, edits: edits, commit: { result in
            guard let setPosterHandler else { throw castingPosterError("Casting poster has no persistence handler.") }
            let color = result.color.isNeutral ? nil : result.color
            let image = try renderPhotoEdits(frame, geometry: result.geometry, color: color)
            working = true
            defer { working = false }
            guard try await setPosterHandler(.selectFrame(time: time, image: image, geometry: result.geometry, color: color)) == false else {
                throw castingPosterError("Casting poster must be saved without embedding artwork.")
            }
            savedTime = time
            savedGeometry = result.geometry
            savedColor = color
            posterThumbnail = fitPhotoImage(image, within: posterThumbnailSize)
        })
    }

    @MainActor
    private func clearCastingPoster() async throws {
        guard let setPosterHandler else { throw castingPosterError("Casting poster has no persistence handler.") }
        working = true
        defer { working = false }
        guard try await setPosterHandler(.clearFrame) == false else {
            throw castingPosterError("Casting poster must be cleared without changing artwork.")
        }
        savedTime = nil; savedGeometry = nil; savedColor = nil
        posterThumbnail = nil
    }

    /// Async PhotoMenu's persistence boundary. Never silently discard a second
    /// edit while a previous export is still running.
    @MainActor
    private func savePosterFromMenu(_ resource: SBJResourceContent) async throws {
        if let previous = posterSaveTask { try await previous.value }
        guard let image = resource.sbjImage?.sbjCGImage else {
            throw NSError(domain: "SBJImaging.MovieViewer", code: 5,
                userInfo: [NSLocalizedDescriptionKey: "Could not decode the poster image."])
        }
        let task = Task { @MainActor in
            working = true
            defer { working = false }
            let shouldEmbed = try await setPosterHandler?(.embedArtwork(image)) ?? true
            if shouldEmbed { try await setPosterFrame(from: url, image: image) }
            await loadPosterThumbnail()
        }
        posterSaveTask = task
        defer { posterSaveTask = nil }
        try await task.value
    }

    @MainActor
    private func clearPosterFromMenu() async throws {
        if let previous = posterSaveTask { try await previous.value }
        let task = Task { @MainActor in
            working = true
            defer { working = false }
            let shouldClearEmbedded = try await setPosterHandler?(.clearArtwork) ?? true
            if shouldClearEmbedded {
                do {
                    try await clearPosterFrame(from: url)
                } catch {
                    // PhotoMenu may replace the detailed failure with a generic alert.
                    NSLog("Movie poster clear failed for %@: %@", url.lastPathComponent,
                          String(describing: error))
                    throw error
                }
            }
            posterHasContent = (try? await hasPosterFrame(from: url)) ?? false
            guard !shouldClearEmbedded || posterHasContent == false else {
                throw NSError(domain: "SBJImaging.MovieViewer", code: 6,
                    userInfo: [NSLocalizedDescriptionKey: "Movie still contains poster artwork after Clear."])
            }
            await loadPosterThumbnail()
        }
        posterSaveTask = task
        defer { posterSaveTask = nil }
        try await task.value
    }

    private static func posterResource(from image: CGImage) -> SBJResourceContent? {
        let data = NSMutableData()
        guard let output = CGImageDestinationCreateWithData(
            data, UTType.png.identifier as CFString, 1, nil
        ) else { return nil }
        CGImageDestinationAddImage(output, image, nil)
        guard CGImageDestinationFinalize(output) else { return nil }
        return SBJResourceContent(data: data as Data, contentType: .png)
    }

}

#if os(macOS)
private struct MovieViewerWindowReader: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { window = view.window }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { window = view.window }
    }
}
#endif

#if targetEnvironment(macCatalyst)
/// Persists the position and dimensions of the movie window, not the poster
/// editor overlay. Uses public Catalyst scene geometry APIs (macCatalyst 16+).
private struct CatalystMovieWindowGeometry: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WindowAttachmentView {
        let view = WindowAttachmentView()
        view.isUserInteractionEnabled = false
        view.onWindowChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window?.windowScene)
        }
        return view
    }

    func updateUIView(_ view: WindowAttachmentView, context: Context) {}

    static func dismantleUIView(_ view: WindowAttachmentView, coordinator: Coordinator) {
        view.onWindowChange = nil
        coordinator.detach()
    }

    final class WindowAttachmentView: UIView {
        var onWindowChange: ((UIWindow?) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            onWindowChange?(window)
        }
    }

    @MainActor
    final class Coordinator {
        nonisolated private static let frameKey = "SBJImaging.MovieViewer.CatalystWindowFrame"
        private weak var scene: UIWindowScene?
        private var observation: NSKeyValueObservation?
        private var pendingObservation: Task<Void, Never>?

        func attach(to newScene: UIWindowScene?) {
            guard scene !== newScene else { return }
            detach()
            guard let newScene else { return }
            scene = newScene

            // Restore before observing so initial system default geometry
            // doesn't overwrite the user's last saved dimensions.
            if let data = UserDefaults.standard.data(forKey: Self.frameKey),
               let frame = try? JSONDecoder().decode(CGRect.self, from: data),
               frame.width > 200, frame.height > 200,
               frame.width <= newScene.screen.bounds.width,
               frame.height <= newScene.screen.bounds.height,
               frame.minX >= 0, frame.minY >= 0,
               frame.maxX <= newScene.screen.bounds.maxX,
               frame.maxY <= newScene.screen.bounds.maxY {
                newScene.requestGeometryUpdate(.Mac(systemFrame: frame)) { error in
                    print("Movie window frame restoration: \(error.localizedDescription)")
                }
            }
            pendingObservation = Task { @MainActor [weak self, weak newScene] in
                // Allow geometry restoration to finish before saving changes.
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self, let newScene,
                      self.scene === newScene else { return }
                self.observation = newScene.observe(\.effectiveGeometry, options: [.new]) { _, change in
                    guard let frame = change.newValue?.systemFrame,
                          frame.width > 200, frame.height > 200,
                          frame.origin != .zero,
                          let data = try? JSONEncoder().encode(frame) else { return }
                    UserDefaults.standard.set(data, forKey: Self.frameKey)
                }
            }
        }

        func detach() {
            pendingObservation?.cancel()
            pendingObservation = nil
            observation?.invalidate()
            observation = nil
            scene = nil
        }
    }
}
#endif
#endif
