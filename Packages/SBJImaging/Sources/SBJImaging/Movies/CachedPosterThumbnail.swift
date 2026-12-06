import SwiftUI
import CoreGraphics

/// A cached thumbnail. When `noPosterTime` and `onToggleNoPoster` are supplied,
/// the thumbnail also owns the nil / no-poster tap interaction. Storage remains
/// the client's responsibility: the callback saves the new time before the
/// client publishes its observable model.
public struct CachedPosterThumbnail: View {
    public let url: URL
    public let time: TimeInterval?
    public let cache: PosterFrameCache
    public let onPreview: (PosterFrameCache.Key) -> Void

    private let geometry: PhotoEditGeometry?
    private let color: PhotoColorAdjustments?
    private let missingPosterBehavior: MissingPosterBehavior
    private let size: CGSize
    private let placeholderSymbol: String
    private let editableTime: Binding<TimeInterval?>?
    private let noPosterTime: TimeInterval

    /// Read-only thumbnail. Negative timestamps are not interpreted as an app
    /// sentinel by this initializer; clients should supply a valid media time.
    public init(url: URL, time: TimeInterval?, cache: PosterFrameCache,
                size: CGSize = CGSize(width: 76, height: 54),
                placeholderSymbol: String = "film",
                missingPosterBehavior: MissingPosterBehavior = .none,
                geometry: PhotoEditGeometry? = nil, color: PhotoColorAdjustments? = nil,
                onPreview: @escaping (PosterFrameCache.Key) -> Void) {
        self.url = url
        self.time = time
        self.cache = cache
        self.size = size
        self.placeholderSymbol = placeholderSymbol
        self.missingPosterBehavior = missingPosterBehavior
        self.geometry = geometry
        self.color = color
        self.editableTime = nil
        self.noPosterTime = -1
        self.onPreview = onPreview
    }

    /// Editable poster timestamp. Negative times display film.fill and a tap
    /// clears the value. Nil displays the ordinary placeholder and a tap writes
    /// the client's no-poster sentinel through this binding.
    /// The binding setter is responsible for persistence and error reporting.
    public init(url: URL, time: Binding<TimeInterval?>, cache: PosterFrameCache,
                size: CGSize = CGSize(width: 76, height: 54),
                placeholderSymbol: String = "film",
                missingPosterBehavior: MissingPosterBehavior = .none,
                geometry: PhotoEditGeometry? = nil, color: PhotoColorAdjustments? = nil,
                noPosterTime: TimeInterval = -1,
                onPreview: @escaping (PosterFrameCache.Key) -> Void) {
        self.url = url
        self.time = time.wrappedValue
        self.cache = cache
        self.size = size
        self.placeholderSymbol = placeholderSymbol
        self.missingPosterBehavior = missingPosterBehavior
        self.geometry = geometry
        self.color = color
        self.editableTime = time
        self.noPosterTime = noPosterTime
        self.onPreview = onPreview
    }

    @State private var lastKey: PosterFrameCache.Key?
    @State private var current: CGImage?

    // Read the binding on every body evaluation. The editable initializer's
    // snapshot is not authoritative after a user edit or a cache eviction.
    private var displayedTime: TimeInterval? {
        if let editableTime { return editableTime.wrappedValue }
        return time
    }
    private var key: PosterFrameCache.Key {
        cache.key(for: url, at: displayedTime, geometry: geometry, color: color)
    }
    private var isInvalidTime: Bool {
        editableTime != nil && displayedTime.map { $0 < 0 } == true
    }

    public var body: some View {
        Button(action: tapped) {
            Group {
                if isInvalidTime {
                    Image(systemName: "film.fill")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(.secondary)
                        .padding(10)
                } else if let current {
                    Image(decorative: current, scale: 1)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: placeholderSymbol)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(.secondary)
                        .padding(10)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .help(tapHelp)
        .task(id: key) {
            let requested = key
            // Evict before consulting the cache. This includes negative results
            // and prevents a changed observable timestamp reusing a stale frame.
            if let previous = lastKey, previous.time != requested.time {
                cache.invalidate(url, old: previous.time, new: requested.time)
            }
            lastKey = requested
            if isInvalidTime {
                current = nil
                cache.cacheMissingPoster(for: requested)
                return
            }
            // A nil casting time means no poster. Do not request or reuse the
            // movie row's embedded artwork for the same URL and nil time.
            if displayedTime == nil && missingPosterBehavior == .skipEmbedded {
                current = nil
                return
            }
            // The first-frame fallback is a distinct extraction policy. Keep
            // it uncached rather than aliasing the nil-time embedded-poster key.
            if displayedTime == nil && missingPosterBehavior == .firstFrame {
                if let frame = try? await getPosterFrame(from: url, ifMissingPoster: .firstFrame) {
                    current = try? renderPhotoEdits(frame, geometry: geometry, color: color)
                } else { current = nil }
                return
            }
            current = cache.cached(requested)?.image
            let entry = await cache.thumbnail(for: requested)
            guard !Task.isCancelled, lastKey == requested else { return }
            current = entry.image
        }
    }

    private var tapHelp: String {
        guard editableTime != nil else { return "Quick Look" }
        if isInvalidTime { return "Clear no-poster mark" }
        if displayedTime == nil { return "Mark no poster" }
        return "Quick Look"
    }

    private func tapped() {
        if let editableTime {
            if isInvalidTime {
                editableTime.wrappedValue = nil
                return
            }
            if displayedTime == nil {
                editableTime.wrappedValue = noPosterTime
                return
            }
        }
        onPreview(key)
    }
}
