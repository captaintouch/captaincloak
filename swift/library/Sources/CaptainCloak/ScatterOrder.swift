/// Produces a deterministic, seeded pseudo-random permutation of indices `0..<totalItems`, one at
/// a time, without materializing the full permutation up front. Given the same `seed` and
/// `totalItems`, encode and decode walk items in the exact same scattered order.
///
/// Index-agnostic: used both to scatter individual pixels (plain LSB) and to scatter blocks
/// (spread-spectrum), whichever the caller is indexing.
///
/// Implemented as a partial Fisher-Yates shuffle backed by a sparse dictionary of swaps, so pulling
/// K indices out of N total costs O(K), not O(N) — important since a short message only needs a
/// tiny fraction of a screen's pixels, and N can be in the millions for a full-resolution screenshot.
struct ScatterOrder: IteratorProtocol {
    private let totalItems: Int
    private var cursor = 0
    private var overrides: [Int: Int] = [:]
    private var rng: SplitMix64

    init(totalItems: Int, seed: UInt64) {
        self.totalItems = totalItems
        self.rng = SplitMix64(seed: seed)
    }

    mutating func next() -> Int? {
        guard cursor < totalItems else { return nil }
        let j = Int.random(in: cursor..<totalItems, using: &rng)
        let atCursor = overrides[cursor] ?? cursor
        let atJ = overrides[j] ?? j
        overrides[cursor] = atJ
        overrides[j] = atCursor
        cursor += 1
        return atJ
    }
}
