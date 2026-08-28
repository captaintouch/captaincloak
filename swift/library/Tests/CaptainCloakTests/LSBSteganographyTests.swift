import XCTest
@testable import CaptainCloak

final class LSBSteganographyTests: XCTestCase {

    func testRoundTrip_shortMessage() throws {
        let image = try Self.makeTestImage(width: 64, height: 64)
        let encoded = try LSBSteganography.encode("Hello, CaptainCloak!", into: image)
        let decoded = try LSBSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, "Hello, CaptainCloak!")
    }

    func testRoundTrip_emptyMessage() throws {
        let image = try Self.makeTestImage(width: 16, height: 16)
        let encoded = try LSBSteganography.encode("", into: image)
        let decoded = try LSBSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, "")
    }

    func testRoundTrip_unicodeMessage() throws {
        let image = try Self.makeTestImage(width: 64, height: 64)
        let message = "Signed: 🕵️‍♂️ pieterjan — build #482"
        let encoded = try LSBSteganography.encode(message, into: image)
        let decoded = try LSBSteganography.decode(from: encoded)
        XCTAssertEqual(decoded, message)
    }

    func testEncode_throwsWhenMessageTooLargeForImage() throws {
        // 2x2 image = 4 pixels * 3 channels = 12 bits of capacity, far below the 64-bit header alone.
        let image = try Self.makeTestImage(width: 2, height: 2)
        XCTAssertThrowsError(try LSBSteganography.encode("this will not fit", into: image)) { error in
            guard case .payloadTooLargeForImage = error as? CaptainCloakError else {
                return XCTFail("Expected payloadTooLargeForImage, got \(error)")
            }
        }
    }

    func testDecode_throwsWhenNoPayloadPresent() throws {
        let plainImage = try Self.makeTestImage(width: 32, height: 32)
        XCTAssertThrowsError(try LSBSteganography.decode(from: plainImage)) { error in
            XCTAssertEqual(error as? CaptainCloakError, .noHiddenPayloadFound)
        }
    }

    func testEncode_scattersTouchedPixelsAcrossTheWholeImageRatherThanTheTopRows() throws {
        let width = 64, height = 64
        let image = try Self.makeTestImage(width: width, height: height)
        // ~648 pixels needed (64-bit header + 235-byte payload) out of 4096 total — if this were
        // still packed sequentially from the top-left, every touched pixel would fall within the
        // top ~11 rows.
        let message = String(repeating: "The quick brown fox jumps over the lazy dog. ", count: 5)
        let encoded = try LSBSteganography.encode(message, into: image)

        let original = try RGBAPixelBuffer.from(cgImage: image)
        let modified = try RGBAPixelBuffer.from(cgImage: encoded)

        var maxTouchedRow = -1
        for pixelIndex in 0..<(width * height) {
            let base = original.pixelOffset(pixelIndex)
            let differs = (0..<3).contains { original.bytes[base + $0] != modified.bytes[base + $0] }
            if differs {
                maxTouchedRow = max(maxTouchedRow, pixelIndex / width)
            }
        }

        XCTAssertGreaterThan(
            maxTouchedRow, height / 2,
            "Expected touched pixels to be scattered across the whole image, not confined to the top rows"
        )
    }

    func testRoundTrip_customSeedMustMatchOnBothEnds() throws {
        let image = try Self.makeTestImage(width: 64, height: 64)
        let encoded = try LSBSteganography.encode("seeded", into: image, seed: 0xDEAD_BEEF)

        XCTAssertEqual(try LSBSteganography.decode(from: encoded, seed: 0xDEAD_BEEF), "seeded")
        XCTAssertThrowsError(try LSBSteganography.decode(from: encoded)) { error in
            XCTAssertEqual(error as? CaptainCloakError, .noHiddenPayloadFound)
        }
    }

    // MARK: - Test helpers

    private static func makeTestImage(width: Int, height: Int) throws -> CGImage {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw CaptainCloakError.imageProcessingFailed
        }

        // A gradient rather than a flat fill, so bit-flipping is exercised against varied source values.
        for y in 0..<height {
            for x in 0..<width {
                let color = CGColor(
                    red: CGFloat(x) / CGFloat(max(width - 1, 1)),
                    green: CGFloat(y) / CGFloat(max(height - 1, 1)),
                    blue: 0.5,
                    alpha: 1
                )
                context.setFillColor(color)
                context.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }

        guard let image = context.makeImage() else {
            throw CaptainCloakError.imageProcessingFailed
        }
        return image
    }
}
