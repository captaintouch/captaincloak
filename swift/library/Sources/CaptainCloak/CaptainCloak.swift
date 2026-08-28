import CoreGraphics

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Public entry point for hiding and recovering a string in an image's pixels via LSB steganography.
///
/// This only survives lossless, pixel-exact copies of the image (e.g. a PNG screenshot).
/// It will not survive JPEG re-encoding, resizing, or a photo taken of a screen — see the
/// project README for more robust approaches if that's a requirement.
public enum CaptainCloak {
    public static func hide(_ message: String, in cgImage: CGImage) throws -> CGImage {
        try LSBSteganography.encode(message, into: cgImage)
    }

    public static func reveal(from cgImage: CGImage) throws -> String {
        try LSBSteganography.decode(from: cgImage)
    }
}

#if canImport(UIKit)
public extension UIImage {
    /// Returns a copy of this image with `message` hidden in its pixels.
    /// - Note: Operates on the raw `cgImage`, ignoring `imageOrientation` metadata —
    ///   pass an image with `.up` orientation for predictable results.
    func hidingMessage(_ message: String) throws -> UIImage {
        guard let cgImage else { throw CaptainCloakError.imageProcessingFailed }
        let encoded = try CaptainCloak.hide(message, in: cgImage)
        return UIImage(cgImage: encoded, scale: scale, orientation: imageOrientation)
    }

    /// Recovers a message previously hidden with `hidingMessage(_:)`.
    func revealingMessage() throws -> String {
        guard let cgImage else { throw CaptainCloakError.imageProcessingFailed }
        return try CaptainCloak.reveal(from: cgImage)
    }
}
#elseif canImport(AppKit)
public extension NSImage {
    /// Returns a copy of this image with `message` hidden in its pixels.
    func hidingMessage(_ message: String) throws -> NSImage {
        guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw CaptainCloakError.imageProcessingFailed
        }
        let encoded = try CaptainCloak.hide(message, in: cgImage)
        return NSImage(cgImage: encoded, size: size)
    }

    /// Recovers a message previously hidden with `hidingMessage(_:)`.
    func revealingMessage() throws -> String {
        guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw CaptainCloakError.imageProcessingFailed
        }
        return try CaptainCloak.reveal(from: cgImage)
    }
}
#endif
