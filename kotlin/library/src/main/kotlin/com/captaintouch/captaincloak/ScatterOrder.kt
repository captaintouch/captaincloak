package com.captaintouch.captaincloak

/**
 * Produces a deterministic, seeded pseudo-random permutation of indices `0 until totalItems`, one
 * at a time, without materializing the full permutation up front. Given the same `seed` and
 * `totalItems`, encode and decode walk items in the exact same scattered order.
 *
 * Index-agnostic: used to scatter blocks across an image for spread-spectrum embedding, but works
 * for any indexed collection of items.
 *
 * Implemented as a partial Fisher-Yates shuffle backed by a sparse map of swaps, so pulling K
 * indices out of N total costs O(K), not O(N) — important since a short message only needs a tiny
 * fraction of a screen's blocks, and N can be large for a full-resolution image.
 */
internal class ScatterOrder(private val totalItems: Int, seed: Long) {
    private var cursor = 0
    private val overrides = HashMap<Int, Int>()
    private val rng = SplitMix64(seed)

    fun next(): Int? {
        if (cursor >= totalItems) return null
        val j = cursor + rng.nextIntBounded(totalItems - cursor)
        val atCursor = overrides[cursor] ?: cursor
        val atJ = overrides[j] ?: j
        overrides[cursor] = atJ
        overrides[j] = atCursor
        cursor += 1
        return atJ
    }
}
