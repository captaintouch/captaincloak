import CoreGraphics

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Public entry point for hiding and recovering a string in an image's pixels.
///
/// Uses block-based spread-spectrum embedding (see `SpreadSpectrumSteganography`): it survives
/// JPEG re-compression and mild resizing, at the cost of lower capacity than plain LSB. It does
/// not yet correct for the perspective distortion a photographed screen introduces. For a
/// lossless-copy-only, higher-capacity alternative (e.g. testing pipelines that never leave PNG),
/// see `LSBSteganography` directly.
public enum CaptainCloak {
    /// - Parameters:
    ///   - seed: Determines which blocks carry the payload and their embedding pattern. Decode
    ///     must use the same seed (and `parameters`) as encode for a given image; it's for
    ///     scattering the payload, not for secrecy.
    public static func hide(
        _ message: String,
        in cgImage: CGImage,
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> CGImage {
        try SpreadSpectrumSteganography.encode(message, into: cgImage, seed: seed, parameters: parameters)
    }

    public static func reveal(
        from cgImage: CGImage,
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> String {
        try SpreadSpectrumSteganography.decode(from: cgImage, seed: seed, parameters: parameters)
    }
}

#if canImport(UIKit)
public extension UIImage {
    /// Returns a copy of this image with `message` hidden in its pixels.
    /// - Note: Operates on the raw `cgImage`, ignoring `imageOrientation` metadata —
    ///   pass an image with `.up` orientation for predictable results.
    func hidingMessage(
        _ message: String,
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> UIImage {
        guard let cgImage else { throw CaptainCloakError.imageProcessingFailed }
        let encoded = try CaptainCloak.hide(message, in: cgImage, seed: seed, parameters: parameters)
        return UIImage(cgImage: encoded, scale: scale, orientation: imageOrientation)
    }

    /// Recovers a message previously hidden with `hidingMessage(_:seed:parameters:)`.
    func revealingMessage(
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> String {
        guard let cgImage else { throw CaptainCloakError.imageProcessingFailed }
        return try CaptainCloak.reveal(from: cgImage, seed: seed, parameters: parameters)
    }
}
#elseif canImport(AppKit)
public extension NSImage {
    /// Returns a copy of this image with `message` hidden in its pixels.
    func hidingMessage(
        _ message: String,
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> NSImage {
        guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw CaptainCloakError.imageProcessingFailed
        }
        let encoded = try CaptainCloak.hide(message, in: cgImage, seed: seed, parameters: parameters)
        return NSImage(cgImage: encoded, size: size)
    }

    /// Recovers a message previously hidden with `hidingMessage(_:seed:parameters:)`.
    func revealingMessage(
        seed: UInt64 = SpreadSpectrumSteganography.defaultSeed,
        parameters: SpreadSpectrumSteganography.Parameters = .default
    ) throws -> String {
        guard let cgImage = cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw CaptainCloakError.imageProcessingFailed
        }
        return try CaptainCloak.reveal(from: cgImage, seed: seed, parameters: parameters)
    }
}
#endif
