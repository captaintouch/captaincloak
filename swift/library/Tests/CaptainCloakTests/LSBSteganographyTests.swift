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
