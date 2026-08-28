import CoreGraphics
import Foundation

/// Hides a UTF-8 string using block-based spread-spectrum embedding: each bit is spread across
/// every pixel in a square block using a balanced pseudo-random ±1 pattern (a "chip sequence"),
/// nudging luminance up for a 1 and down for a 0. Decoding correlates each block's received
/// luminance against the same chip sequence (a matched filter) — a positive correlation reads
/// back a 1, negative reads back a 0 — so no reference to the original image is needed.
///
/// This survives JPEG re-compression and mild resizing, unlike plain LSB. It does *not* yet
/// correct for the perspective distortion, rotation, or heavy sensor noise a camera photo of a
/// screen introduces — a camera-robust version would still need alignment/fiducial markers,
/// forward error correction, and tiling the payload redundantly across the frame.
public enum SpreadSpectrumSteganography {

    private static let headerBitCount = 64
    private static let magic: [UInt8] = Array("CCLK".utf8)
    public static let defaultSeed: UInt64 = 0x4361_7074_436C_6F6B

    public struct Parameters {
        /// Side length, in pixels, of the square block that carries one bit.
        public var blockSize: Int
        /// How much to nudge each pixel's luminance, out of 255. Higher survives more
        /// compression/noise but becomes more visible.
        public var strength: Int

        public init(blockSize: Int = 8, strength: Int = 8) {
            self.blockSize = blockSize
            self.strength = strength
        }

        public static let `default` = Parameters()
    }

    public static func encode(
        _ message: String,
        into cgImage: CGImage,
        seed: UInt64 = defaultSeed,
        parameters: Parameters = .default
    ) throws -> CGImage {
        let payloadBytes = Array(message.utf8)
        guard payloadBytes.count <= Int(UInt32.max) else {
            throw CaptainCloakError.payloadTooLargeForImage(requiredBits: .max, availableBits: 0)
        }

        let lengthBytes = withUnsafeBytes(of: UInt32(payloadBytes.count).bigEndian, Array.init)
        let bits = bitsFromBytes(magic + lengthBytes + payloadBytes)

        var buffer = try RGBAPixelBuffer.from(cgImage: cgImage)
        let grid = BlockGrid(imageWidth: buffer.width, imageHeight: buffer.height, blockSize: parameters.blockSize)

        guard bits.count <= grid.blockCount else {
            throw CaptainCloakError.payloadTooLargeForImage(requiredBits: bits.count, availableBits: grid.blockCount)
        }

        var order = ScatterOrder(totalItems: grid.blockCount, seed: seed)
        for bitIndex in 0..<bits.count {
            guard let blockIndex = order.next() else { break } // unreachable given the capacity check above
            let chip = ChipSequence.generate(length: grid.pixelsPerBlock, seed: chipSeed(base: seed, bitIndex: bitIndex))
            let delta = (bits[bitIndex] == 1 ? 1 : -1) * parameters.strength

            for (i, pixelIndex) in grid.pixelIndices(ofBlock: blockIndex).enumerated() {
                let base = buffer.pixelOffset(pixelIndex)
                let shift = Int(chip[i]) * delta
                for channel in 0..<3 { // R, G, B — alpha untouched
                    buffer.bytes[base + channel] = UInt8(clamping: Int(buffer.bytes[base + channel]) + shift)
                }
            }
        }

        return try buffer.toCGImage()
    }

    public static func decode(
        from cgImage: CGImage,
        seed: UInt64 = defaultSeed,
        parameters: Parameters = .default
    ) throws -> String {
        let buffer = try RGBAPixelBuffer.from(cgImage: cgImage)
        let grid = BlockGrid(imageWidth: buffer.width, imageHeight: buffer.height, blockSize: parameters.blockSize)
        var order = ScatterOrder(totalItems: grid.blockCount, seed: seed)
        var bitIndex = 0

        func readBits(_ count: Int) -> [UInt8]? {
            var result: [UInt8] = []
            result.reserveCapacity(count)
            for _ in 0..<count {
                guard let blockIndex = order.next() else { return nil }
                let chip = ChipSequence.generate(length: grid.pixelsPerBlock, seed: chipSeed(base: seed, bitIndex: bitIndex))
                bitIndex += 1

                var correlation = 0
                for (i, pixelIndex) in grid.pixelIndices(ofBlock: blockIndex).enumerated() {
                    let base = buffer.pixelOffset(pixelIndex)
                    let luminance = luma(
                        r: buffer.bytes[base], g: buffer.bytes[base + 1], b: buffer.bytes[base + 2]
                    )
                    correlation += luminance * Int(chip[i])
                }
                result.append(correlation > 0 ? 1 : 0)
            }
            return result
        }

        guard let magicBits = readBits(32), bytesFromBits(magicBits) == magic else {
            throw CaptainCloakError.noHiddenPayloadFound
        }
        guard let lengthBits = readBits(32) else {
            throw CaptainCloakError.noHiddenPayloadFound
        }
        let lengthBytes = bytesFromBits(lengthBits)
        let payloadLength = Int(
            UInt32(lengthBytes[0]) << 24 | UInt32(lengthBytes[1]) << 16
                | UInt32(lengthBytes[2]) << 8 | UInt32(lengthBytes[3])
        )

        let maxPossiblePayloadBytes = (grid.blockCount - headerBitCount) / 8
        guard payloadLength >= 0, payloadLength <= maxPossiblePayloadBytes else {
            throw CaptainCloakError.corruptedPayload
        }
        guard payloadLength > 0 else { return "" }

        guard let payloadBits = readBits(payloadLength * 8) else {
            throw CaptainCloakError.corruptedPayload
        }
        let payloadBytes = bytesFromBits(payloadBits)

        guard let message = String(bytes: payloadBytes, encoding: .utf8) else {
            throw CaptainCloakError.corruptedPayload
        }
        return message
    }

    private static func chipSeed(base: UInt64, bitIndex: Int) -> UInt64 {
        base &+ UInt64(bitIndex) &* 0x9E37_79B9_7F4A_7C15
    }

    /// ITU-R BT.601 luma, coefficients scaled by 1000 to stay in integer math.
    private static func luma(r: UInt8, g: UInt8, b: UInt8) -> Int {
        (299 * Int(r) + 587 * Int(g) + 114 * Int(b)) / 1000
    }

    private static func bitsFromBytes(_ bytes: [UInt8]) -> [UInt8] {
        bytes.flatMap { byte in (0..<8).map { (byte >> (7 - $0)) & 1 } }
    }

    private static func bytesFromBits(_ bits: [UInt8]) -> [UInt8] {
        stride(from: 0, to: bits.count, by: 8).map { start in
            bits[start..<start + 8].reduce(UInt8(0)) { ($0 << 1) | $1 }
        }
    }
}
