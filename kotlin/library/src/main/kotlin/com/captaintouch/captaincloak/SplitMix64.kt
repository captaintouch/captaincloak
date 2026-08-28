package com.captaintouch.captaincloak

/**
 * A small, fast, deterministic pseudo-random number generator (not cryptographically secure).
 * Used only to derive a reproducible scatter order shared between encode and decode — never for
 * anything that needs to be unpredictable to an adversary.
 */
internal class SplitMix64(seed: Long) {
    private var state: Long = seed

    private fun nextLong(): Long {
        state += GOLDEN_GAMMA
        var z = state
        z = (z xor (z ushr 30)) * MIX_1
        z = (z xor (z ushr 27)) * MIX_2
        return z xor (z ushr 31)
    }

    /** A uniformly distributed value in `0 until bound`, via rejection sampling (no modulo bias). */
    fun nextIntBounded(bound: Int): Int {
        require(bound > 0) { "bound must be positive, got $bound" }
        val boundL = bound.toLong()
        while (true) {
            val bits = nextLong() ushr 1 // non-negative, 63 usable bits
            val value = bits % boundL
            if (bits - value + (boundL - 1) >= 0) return value.toInt()
        }
    }

    private companion object {
        // The standard SplitMix64 constants. Kotlin's hex Long literals must fit
        // Long.MIN_VALUE..Long.MAX_VALUE, so each is written as its negative two's-complement
        // form — bit-for-bit identical to the canonical unsigned constant named in each comment.
        const val GOLDEN_GAMMA: Long = -0x61c8864680b583ebL // 0x9E3779B97F4A7C15
        const val MIX_1: Long = -0x40a7b892e31b1a47L // 0xBF58476D1CE4E5B9
        const val MIX_2: Long = -0x6b2fb644ecceee15L // 0x94D049BB133111EB
    }
}
