import CoreGraphics
import Foundation
import XCTest
@testable import CaptainCloak

final class SpreadSpectrumSteganographyTests: XCTestCase {

    func testRoundTrip_shortMessage() throws {
        let image = try Self.makeGradientImage(width: 256, height: 256)
        let encoded = try SpreadSpectrumSteganography.encode("Hello, CaptainCloak!", into: image)
        let decoded = try SpreadSpectrumSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, "Hello, CaptainCloak!")
    }

    func testRoundTrip_emptyMessage() throws {
        // Deliberately shallow gradient relative to block size (128px wide vs. an 8px block) so
        // the block-local luminance variation stays small relative to the embedding strength —
        // see the correlation-margin reasoning in SpreadSpectrumSteganography's design notes.
        let image = try Self.makeGradientImage(width: 128, height: 128)
        let encoded = try SpreadSpectrumSteganography.encode("", into: image)
        let decoded = try SpreadSpectrumSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, "")
    }

    func testRoundTrip_unicodeMessage() throws {
        let image = try Self.makeGradientImage(width: 256, height: 256)
        let message = "Signed: 🕵️‍♂️ pieterjan — build #482"
        let encoded = try SpreadSpectrumSteganography.encode(message, into: image)
        let decoded = try SpreadSpectrumSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, message)
    }

    func testEncode_throwsWhenMessageTooLargeForImage() throws {
        // 8x8 image with the default 8x8 block size = a single block = 1 bit of capacity.
        let image = try Self.makeGradientImage(width: 8, height: 8)
        XCTAssertThrowsError(try SpreadSpectrumSteganography.encode("this will not fit", into: image)) { error in
            guard case .payloadTooLargeForImage = error as? CaptainCloakError else {
                return XCTFail("Expected payloadTooLargeForImage, got \(error)")
            }
        }
    }

    func testDecode_throwsWhenNoPayloadPresent() throws {
        let plainImage = try Self.makeGradientImage(width: 128, height: 128)
        XCTAssertThrowsError(try SpreadSpectrumSteganography.decode(from: plainImage)) { error in
            XCTAssertEqual(error as? CaptainCloakError, .noHiddenPayloadFound)
        }
    }

    func testRoundTrip_customSeedMustMatchOnBothEnds() throws {
        let image = try Self.makeGradientImage(width: 256, height: 256)
        let encoded = try SpreadSpectrumSteganography.encode("seeded", into: image, seed: 0xDEAD_BEEF)

        XCTAssertEqual(try SpreadSpectrumSteganography.decode(from: encoded, seed: 0xDEAD_BEEF), "seeded")
        XCTAssertThrowsError(try SpreadSpectrumSteganography.decode(from: encoded)) { error in
            XCTAssertEqual(error as? CaptainCloakError, .noHiddenPayloadFound)
        }
    }

    // MARK: - Test helpers

    /// Builds a smooth gradient image directly from a raw byte buffer (rather than many
    /// individual `CGContext` fills) so larger test images stay fast to generate.
    private static func makeGradientImage(width: Int, height: Int) throws -> CGImage {
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        var bytes = [UInt8](repeating: 255, count: bytesPerRow * height)

        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * bytesPerPixel
                bytes[offset] = UInt8(x * 255 / max(width - 1, 1))
                bytes[offset + 1] = UInt8(y * 255 / max(height - 1, 1))
                bytes[offset + 2] = 128
                bytes[offset + 3] = 255
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(
            rawValue: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        )

        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: bitmapInfo,
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
              )
        else {
            throw CaptainCloakError.imageProcessingFailed
        }
        return image
    }
}
