import CoreGraphics
import Foundation

/// Hides a UTF-8 string in the least-significant bit of pixel R, G, and B channels (alpha is
/// left untouched), scattered across the whole image in a seeded pseudo-random order rather than
/// packed into a corner. This is a lossless-only technique: it survives exact pixel copies (e.g.
/// a PNG screenshot) but will not survive JPEG re-encoding, resizing, or a photo taken of the
/// screen.
public enum LSBSteganography {

    /// 4 magic bytes ("CCLK") + 4-byte big-endian payload length, in bits.
    private static let headerBitCount = 64
    private static let magic: [UInt8] = Array("CCLK".utf8)

    /// Used when the caller doesn't supply their own seed. Encode and decode must agree on the
    /// seed for a given image — it determines which pixels carry the payload, not an encryption key.
    public static let defaultSeed: UInt64 = 0x4361_7074_436C_6F6B

    public static func encode(_ message: String, into cgImage: CGImage, seed: UInt64 = defaultSeed) throws -> CGImage {
        let payloadBytes = Array(message.utf8)
        guard payloadBytes.count <= Int(UInt32.max) else {
            throw CaptainCloakError.payloadTooLargeForImage(requiredBits: .max, availableBits: 0)
        }

        let lengthBytes = withUnsafeBytes(of: UInt32(payloadBytes.count).bigEndian, Array.init)
        let allBytes = magic + lengthBytes + payloadBytes
        let bits = bitsFromBytes(allBytes)

        var buffer = try RGBAPixelBuffer.from(cgImage: cgImage)

        let pixelCount = buffer.width * buffer.height
        let availableBits = pixelCount * 3
        guard bits.count <= availableBits else {
            throw CaptainCloakError.payloadTooLargeForImage(requiredBits: bits.count, availableBits: availableBits)
        }

        var order = ScatterOrder(totalItems: pixelCount, seed: seed)
        var bitIndex = 0
        while bitIndex < bits.count {
            guard let pixelIndex = order.next() else { break } // unreachable given the capacity check above
            let base = buffer.pixelOffset(pixelIndex)
            for channel in 0..<3 where bitIndex < bits.count { // R, G, B
                buffer.bytes[base + channel] = (buffer.bytes[base + channel] & 0xFE) | bits[bitIndex]
                bitIndex += 1
            }
        }

        return try buffer.toCGImage()
    }

    public static func decode(from cgImage: CGImage, seed: UInt64 = defaultSeed) throws -> String {
        let buffer = try RGBAPixelBuffer.from(cgImage: cgImage)
        let pixelCount = buffer.width * buffer.height
        var reader = BitReader(buffer: buffer, order: ScatterOrder(totalItems: pixelCount, seed: seed))

        guard let magicBits = reader.readBits(32), bytesFromBits(magicBits) == magic else {
            throw CaptainCloakError.noHiddenPayloadFound
        }
        guard let lengthBits = reader.readBits(32) else {
            throw CaptainCloakError.noHiddenPayloadFound
        }
        let lengthBytes = bytesFromBits(lengthBits)
        let payloadLength = Int(
            UInt32(lengthBytes[0]) << 24 | UInt32(lengthBytes[1]) << 16
                | UInt32(lengthBytes[2]) << 8 | UInt32(lengthBytes[3])
        )

        let maxPossiblePayloadBytes = (pixelCount * 3 - headerBitCount) / 8
        guard payloadLength >= 0, payloadLength <= maxPossiblePayloadBytes else {
            throw CaptainCloakError.corruptedPayload
        }
        guard payloadLength > 0 else { return "" }

        guard let payloadBits = reader.readBits(payloadLength * 8) else {
            throw CaptainCloakError.corruptedPayload
        }
        let payloadBytes = bytesFromBits(payloadBits)

        guard let message = String(bytes: payloadBytes, encoding: .utf8) else {
            throw CaptainCloakError.corruptedPayload
        }
        return message
    }

    private static func bitsFromBytes(_ bytes: [UInt8]) -> [UInt8] {
        bytes.flatMap { byte in (0..<8).map { (byte >> (7 - $0)) & 1 } }
    }

    private static func bytesFromBits(_ bits: [UInt8]) -> [UInt8] {
        stride(from: 0, to: bits.count, by: 8).map { start in
            bits[start..<start + 8].reduce(UInt8(0)) { ($0 << 1) | $1 }
        }
    }

    private struct BitReader {
        let buffer: RGBAPixelBuffer
        var order: ScatterOrder
        var currentPixelBase: Int?
        var channel = 0

        mutating func readBits(_ count: Int) -> [UInt8]? {
            var result: [UInt8] = []
            result.reserveCapacity(count)
            for _ in 0..<count {
                if channel == 0 {
                    guard let pixelIndex = order.next() else { return nil }
                    currentPixelBase = buffer.pixelOffset(pixelIndex)
                }
                guard let base = currentPixelBase else { return nil }
                result.append(buffer.bytes[base + channel] & 1)
                channel += 1
                if channel == 3 { channel = 0 }
            }
            return result
        }
    }
}
