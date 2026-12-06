import Foundation
import CoreGraphics

public enum PhotoEditRenderError: LocalizedError {
    case failed
    public var errorDescription: String? { "Could not render image edits." }
}

/// Render non-destructive edits on an arbitrary source image, then optionally fit.
public func renderPhotoEdits(_ image: CGImage, geometry: PhotoEditGeometry?,
                       color: PhotoColorAdjustments?, fitting size: CGSize? = nil) throws -> CGImage {
    if let geometry {
        #if !os(watchOS) && (canImport(UIKit) || canImport(AppKit))
        guard let result = PhotoEditRenderer.render(image: image, geometry: geometry,
            color: color ?? .init(), options: .default) else { throw PhotoEditRenderError.failed }
        return fitPhotoImage(result, within: size) ?? result
        #else
        throw PhotoEditRenderError.failed
        #endif
    }
    if let color, !color.isNeutral {
        #if canImport(CoreImage) && !os(watchOS)
        guard let result = color.applying(to: image) else { throw PhotoEditRenderError.failed }
        return fitPhotoImage(result, within: size) ?? result
        #else
        throw PhotoEditRenderError.failed
        #endif
    }
    return fitPhotoImage(image, within: size) ?? image
}

func fitPhotoImage(_ image: CGImage?, within size: CGSize?) -> CGImage? {
    guard let image else { return nil }
    guard let size,
          size.width.isFinite, size.height.isFinite,
          size.width >= 1, size.height >= 1 else { return image }

    let factor = min(1, size.width / CGFloat(image.width), size.height / CGFloat(image.height))
    guard factor < 1 else { return image }

    let width = max(1, Int((CGFloat(image.width) * factor).rounded()))
    let height = max(1, Int((CGFloat(image.height) * factor).rounded()))
    guard let context = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return image }

    context.interpolationQuality = .high
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage() ?? image
}
