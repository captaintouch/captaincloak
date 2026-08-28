package com.captaintouch.captaincloak

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertTrue

class SpreadSpectrumSteganographyTest {

    @Test
    fun roundTrip_shortMessage() {
        val image = gradientImage(256, 256)
        val encoded = SpreadSpectrumSteganography.encode("Hello, CaptainCloak!", image)
        val decoded = SpreadSpectrumSteganography.decode(encoded)
        assertEquals("Hello, CaptainCloak!", decoded)
    }

    @Test
    fun roundTrip_emptyMessage() {
        // Deliberately shallow gradient relative to block size (128px wide vs. an 8px block) so
        // the block-local luminance variation stays small relative to the embedding strength.
        val image = gradientImage(128, 128)
        val encoded = SpreadSpectrumSteganography.encode("", image)
        val decoded = SpreadSpectrumSteganography.decode(encoded)
        assertEquals("", decoded)
    }

    @Test
    fun roundTrip_unicodeMessage() {
        val image = gradientImage(256, 256)
        val message = "Signed: 🕵️‍♂️ pieterjan — build #482"
        val encoded = SpreadSpectrumSteganography.encode(message, image)
        val decoded = SpreadSpectrumSteganography.decode(encoded)
        assertEquals(message, decoded)
    }

    @Test
    fun encode_throwsWhenMessageTooLargeForImage() {
        // 8x8 image with the default 8x8 block size = a single block = 1 bit of capacity.
        val image = gradientImage(8, 8)
        assertFailsWith<CaptainCloakError.PayloadTooLargeForImage> {
            SpreadSpectrumSteganography.encode("this will not fit", image)
        }
    }

    @Test
    fun decode_throwsWhenNoPayloadPresent() {
        val plainImage = gradientImage(128, 128)
        assertFailsWith<CaptainCloakError.NoHiddenPayloadFound> {
            SpreadSpectrumSteganography.decode(plainImage)
        }
    }

    @Test
    fun roundTrip_customSeedMustMatchOnBothEnds() {
        val image = gradientImage(256, 256)
        val encoded = SpreadSpectrumSteganography.encode("seeded", image, seed = 0xDEADBEEFL)

        assertEquals("seeded", SpreadSpectrumSteganography.decode(encoded, seed = 0xDEADBEEFL))
        assertFailsWith<CaptainCloakError.NoHiddenPayloadFound> {
            SpreadSpectrumSteganography.decode(encoded)
        }
    }

    @Test
    fun encode_scattersTouchedPixelsAcrossTheWholeImageRatherThanOneCorner() {
        // Spread-spectrum carries 1 bit per block (not 3 bits per pixel like LSB), so this needs
        // more capacity than a 256x256 image (1024 blocks at the default 8x8 block size) offers
        // for a ~1900-bit payload; 512x512 (4096 blocks) leaves comfortable headroom.
        val width = 512
        val height = 512
        val image = gradientImage(width, height)
        val message = "The quick brown fox jumps over the lazy dog. ".repeat(5)
        val encoded = SpreadSpectrumSteganography.encode(message, image)

        var maxTouchedRow = -1
        for (pixelIndex in 0 until width * height) {
            if (image.pixels[pixelIndex] != encoded.pixels[pixelIndex]) {
                maxTouchedRow = maxOf(maxTouchedRow, pixelIndex / width)
            }
        }

        assertTrue(
            maxTouchedRow > height / 2,
            "Expected touched pixels to be scattered across the whole image, not confined to the top rows (max touched row was $maxTouchedRow)"
        )
    }

    // MARK: - Test helpers

    /** A smooth ARGB gradient, opaque, built directly as pixel data (fast, no image I/O). */
    private fun gradientImage(width: Int, height: Int): ArgbImage {
        val pixels = IntArray(width * height)
        for (y in 0 until height) {
            for (x in 0 until width) {
                val r = x * 255 / maxOf(width - 1, 1)
                val g = y * 255 / maxOf(height - 1, 1)
                val b = 128
                pixels[y * width + x] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
            }
        }
        return ArgbImage(width, height, pixels)
    }
}
