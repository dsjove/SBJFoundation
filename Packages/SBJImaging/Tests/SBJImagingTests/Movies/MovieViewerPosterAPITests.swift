#if os(macOS) || os(iOS) || os(visionOS)
import Foundation
import CoreGraphics
import Testing
import SBJFileResources
@testable import SBJImaging

@Suite("Movie viewer poster API")
struct MovieViewerPosterAPITests {
    @Test func defaultOptionsAndConfigurations() {
        let defaults = MovieViewerOptions()
        #expect(defaults.posterMode == .embeddedArtwork)
        #expect(defaults.allowsColorAdjustments)
        let casting = MovieViewerOptions(posterMode: .frameSelection, allowsColorAdjustments: false)
        #expect(casting.posterMode == .frameSelection)
        #expect(!casting.allowsColorAdjustments)
        let playbackOnly = MovieViewerOptions(posterMode: .none)
        #expect(playbackOnly.posterMode == .none)
    }

    @Test func renderingAndSizingAreIndependentOfMovieExtraction() throws {
        let context = CGContext(data: nil, width: 20, height: 10,
            bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = context.makeImage()!
        let result = try renderPhotoEdits(image, geometry: nil, color: nil, fitting: CGSize(width: 8, height: 8))
        #expect(result.width == 8)
        #expect(result.height == 4)
    }

    @Test @MainActor func handlerCanDeclineEmbedding() async throws {
        let handler: MoviePosterHandler = { action in
            guard case .selectFrame(let time, let image, _, _) = action else {
                Issue.record("Expected a frame selection")
                return false
            }
            #expect(time == 1.5)
            #expect(image.width == 1)
            return false
        }
        let space = CGColorSpaceCreateDeviceRGB()
        let context = CGContext(data: nil, width: 1, height: 1,
                                bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let image = context.makeImage()!
        #expect(try await handler(.selectFrame(time: 1.5, image: image)) == false)
    }

    @Test @MainActor func clearOperationsAreDistinct() async throws {
        var clearedFrame = false
        var clearedArtwork = false
        let handler: MoviePosterHandler = { action in
            switch action {
            case .clearFrame: clearedFrame = true
            case .clearArtwork: clearedArtwork = true
            default: Issue.record("Unexpected poster action")
            }
            return false
        }
        #expect(try await handler(.clearFrame) == false)
        #expect(clearedFrame && !clearedArtwork)
        #expect(try await handler(.clearArtwork) == false)
        #expect(clearedArtwork)
    }


}
#endif
