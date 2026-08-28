package com.captaintouch.captaincloak

import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException
import java.nio.charset.CodingErrorAction
import java.nio.charset.StandardCharsets

/**
 * Hides a UTF-8 string using block-based spread-spectrum embedding: each bit is spread across
 * every pixel in a square block using a balanced pseudo-random +/-1 pattern (a "chip sequence"),
 * nudging luminance up for a 1 and down for a 0. Decoding correlates each block's received
 * luminance against the same chip sequence (a matched filter) — a positive correlation reads back
 * a 1, negative reads back a 0 — so no reference to the original image is needed.
 *
 * This survives JPEG re-compression and mild resizing. It does *not* yet correct for the
 * perspective distortion, rotation, or heavy sensor noise a camera photo of a screen introduces —
 * a camera-robust version would still need alignment/fiducial markers, forward error correction,
 * and tiling the payload redundantly across the frame.
 */
public object SpreadSpectrumSteganography {

    private const val HEADER_BIT_COUNT = 64
    private val MAGIC: ByteArray = byteArrayOf('C'.code.toByte(), 'C'.code.toByte(), 'L'.code.toByte(), 'K'.code.toByte())
    public const val DEFAULT_SEED: Long = 0x4361_7074_436C_6F6BL // "CaptClok"

    public data class Parameters(
        /** Side length, in pixels, of the square block that carries one bit. */
        val blockSize: Int = 8,
        /**
         * How much to nudge each pixel's luminance, out of 255. Higher survives more
         * compression/noise but becomes more visible.
         */
        val strength: Int = 8
    )

    public fun encode(
        message: String,
        image: ArgbImage,
        seed: Long = DEFAULT_SEED,
        parameters: Parameters = Parameters()
    ): ArgbImage {
        val payloadBytes = message.toByteArray(StandardCharsets.UTF_8)
        val lengthBytes = intToBigEndianBytes(payloadBytes.size)
        val bits = bitsFromBytes(MAGIC + lengthBytes + payloadBytes)

        val pixels = image.pixels.copyOf()
        val grid = BlockGrid(image.width, image.height, parameters.blockSize)

        if (bits.size > grid.blockCount) {
            throw CaptainCloakError.PayloadTooLargeForImage(requiredBits = bits.size, availableBits = grid.blockCount)
        }

        val order = ScatterOrder(grid.blockCount, seed)
        var bitIndex = 0
        while (bitIndex < bits.size) {
            val blockIndex = order.next() ?: break // unreachable given the capacity check above
            val chip = ChipSequence.generate(grid.pixelsPerBlock, chipSeed(seed, bitIndex))
            val delta = (if (bits[bitIndex] == 1) 1 else -1) * parameters.strength

            grid.pixelIndices(blockIndex).forEachIndexed { i, pixelIndex ->
                pixels[pixelIndex] = nudgeArgb(pixels[pixelIndex], chip[i] * delta)
            }
            bitIndex += 1
        }

        return ArgbImage(image.width, image.height, pixels)
    }

    public fun decode(
        image: ArgbImage,
        seed: Long = DEFAULT_SEED,
        parameters: Parameters = Parameters()
    ): String {
        val grid = BlockGrid(image.width, image.height, parameters.blockSize)
        val order = ScatterOrder(grid.blockCount, seed)
        var bitIndex = 0

        fun readBits(count: Int): IntArray? {
            val result = IntArray(count)
            for (k in 0 until count) {
                val blockIndex = order.next() ?: return null
                val chip = ChipSequence.generate(grid.pixelsPerBlock, chipSeed(seed, bitIndex))
                bitIndex += 1

                var correlation = 0
                grid.pixelIndices(blockIndex).forEachIndexed { i, pixelIndex ->
                    correlation += luma(image.pixels[pixelIndex]) * chip[i]
                }
                result[k] = if (correlation > 0) 1 else 0
            }
            return result
        }

        val magicBits = readBits(32) ?: throw CaptainCloakError.NoHiddenPayloadFound()
        if (!bytesFromBits(magicBits).contentEquals(MAGIC)) {
            throw CaptainCloakError.NoHiddenPayloadFound()
        }
        val lengthBits = readBits(32) ?: throw CaptainCloakError.NoHiddenPayloadFound()
        val payloadLength = bigEndianBytesToInt(bytesFromBits(lengthBits))

        val maxPossiblePayloadBytes = (grid.blockCount - HEADER_BIT_COUNT) / 8
        if (payloadLength < 0 || payloadLength > maxPossiblePayloadBytes) {
            throw CaptainCloakError.CorruptedPayload()
        }
        if (payloadLength == 0) return ""

        val payloadBits = readBits(payloadLength * 8) ?: throw CaptainCloakError.CorruptedPayload()
        val payloadBytes = bytesFromBits(payloadBits)

        return decodeStrictUtf8(payloadBytes) ?: throw CaptainCloakError.CorruptedPayload()
    }

    // 0x9E3779B97F4A7C15 (the golden-ratio mixing constant) written as its negative two's-complement
    // form — Kotlin's hex Long literals must fit Long.MIN_VALUE..Long.MAX_VALUE.
    private const val CHIP_SEED_MULTIPLIER: Long = -0x61c8864680b583ebL

    private fun chipSeed(base: Long, bitIndex: Int): Long = base + bitIndex.toLong() * CHIP_SEED_MULTIPLIER

    /** ITU-R BT.601 luma, coefficients scaled by 1000 to stay in integer math. */
    private fun luma(argb: Int): Int {
        val r = (argb ushr 16) and 0xFF
        val g = (argb ushr 8) and 0xFF
        val b = argb and 0xFF
        return (299 * r + 587 * g + 114 * b) / 1000
    }

    private fun nudgeArgb(argb: Int, shift: Int): Int {
        val a = (argb ushr 24) and 0xFF
        val r = clampByte(((argb ushr 16) and 0xFF) + shift)
        val g = clampByte(((argb ushr 8) and 0xFF) + shift)
        val b = clampByte((argb and 0xFF) + shift)
        return (a shl 24) or (r shl 16) or (g shl 8) or b
    }

    private fun clampByte(value: Int): Int = value.coerceIn(0, 255)

    private fun bitsFromBytes(bytes: ByteArray): IntArray {
        val bits = IntArray(bytes.size * 8)
        var i = 0
        for (byte in bytes) {
            val b = byte.toInt() and 0xFF
            for (shift in 7 downTo 0) {
                bits[i] = (b shr shift) and 1
                i += 1
            }
        }
        return bits
    }

    private fun bytesFromBits(bits: IntArray): ByteArray {
        val bytes = ByteArray(bits.size / 8)
        for (i in bytes.indices) {
            var value = 0
            for (j in 0 until 8) {
                value = (value shl 1) or bits[i * 8 + j]
            }
            bytes[i] = value.toByte()
        }
        return bytes
    }

    private fun intToBigEndianBytes(value: Int): ByteArray = byteArrayOf(
        (value ushr 24).toByte(),
        (value ushr 16).toByte(),
        (value ushr 8).toByte(),
        value.toByte()
    )

    private fun bigEndianBytesToInt(bytes: ByteArray): Int =
        ((bytes[0].toInt() and 0xFF) shl 24) or
            ((bytes[1].toInt() and 0xFF) shl 16) or
            ((bytes[2].toInt() and 0xFF) shl 8) or
            (bytes[3].toInt() and 0xFF)

    /**
     * Strict UTF-8 decoding: unlike `String(ByteArray, Charset)`, which silently substitutes
     * invalid sequences, this reports failure — needed to actually detect a corrupted payload
     * rather than quietly returning garbage.
     */
    private fun decodeStrictUtf8(bytes: ByteArray): String? {
        val decoder = StandardCharsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT)
        return try {
            decoder.decode(ByteBuffer.wrap(bytes)).toString()
        } catch (e: CharacterCodingException) {
            null
        }
    }
}
