import CoreGraphics

/// A raw, premultiplied RGBA8 view of an image's pixels, laid out top-to-bottom, row-major,
/// 4 bytes per pixel (R, G, B, A). Used so pixel-level bit twiddling doesn't have to go through
/// CGImage/CGContext APIs for every read or write.
///
/// Premultiplied (rather than straight) alpha is used because `CGContext` only supports a
/// handful of pixel formats, and straight alpha isn't one of them for a drawable RGB context.
/// The alpha channel itself is never modified, and bytes are copied verbatim between buffers
/// (never re-drawn through a scaling/format-converting path), so this doesn't affect the hidden
/// bits as long as encode and decode both go through this same representation.
struct RGBAPixelBuffer {
    let width: Int
    let height: Int
    var bytes: [UInt8]

    private static let bytesPerPixel = 4

    private static var bitmapInfo: UInt32 {
        CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    }

    static func from(cgImage: CGImage) throws -> RGBAPixelBuffer {
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerRow = bytesPerPixel * width

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ), let contextData = context.data else {
            throw CaptainCloakError.imageProcessingFailed
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        let bytes = [UInt8](UnsafeRawBufferPointer(start: contextData, count: bytesPerRow * height))
        return RGBAPixelBuffer(width: width, height: height, bytes: bytes)
    }

    func toCGImage() throws -> CGImage {
        let bytesPerRow = Self.bytesPerPixel * width
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: Self.bitmapInfo
        ), let contextData = context.data else {
            throw CaptainCloakError.imageProcessingFailed
        }

        bytes.withUnsafeBytes { raw in
            contextData.copyMemory(from: raw.baseAddress!, byteCount: raw.count)
        }

        guard let image = context.makeImage() else {
            throw CaptainCloakError.imageProcessingFailed
        }
        return image
    }

    /// Byte offset of a pixel's first channel (R) within `bytes`.
    func pixelOffset(_ pixelIndex: Int) -> Int {
        pixelIndex * Self.bytesPerPixel
    }
}
