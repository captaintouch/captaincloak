package com.captaintouch.captaincloak

/**
 * A balanced pseudo-random +/-1 sequence ("chip sequence") of a given length, deterministic given
 * a seed. This is the per-bit spreading pattern in spread-spectrum embedding: adding
 * `strength * chip[i]` to pixel i's luminance encodes a 1, subtracting encodes a 0. Recovering the
 * bit is done by correlating a received block's luminance against the same chip sequence (a
 * matched filter) — no need for the original image. Balanced (equal count of +1 and -1) so a
 * block's own local brightness contributes ~0 to that correlation.
 */
internal object ChipSequence {
    fun generate(length: Int, seed: Long): IntArray {
        val chips = IntArray(length) { if (it % 2 == 0) 1 else -1 }
        val rng = SplitMix64(seed)
        for (i in length - 1 downTo 1) {
            val j = rng.nextIntBounded(i + 1)
            val tmp = chips[i]
            chips[i] = chips[j]
            chips[j] = tmp
        }
        return chips
    }
}
