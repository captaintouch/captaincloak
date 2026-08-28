/// A balanced pseudo-random ±1 sequence ("chip sequence") of a given length, deterministic given
/// a seed. This is the per-bit spreading pattern in spread-spectrum embedding: adding
/// `strength * chip[i]` to pixel i's luminance encodes a 1, subtracting encodes a 0. Recovering
/// the bit is done by correlating a received block's luminance against the same chip sequence
/// (a matched filter) — no need for the original image. Balanced (equal count of +1 and -1) so a
/// block's own local brightness contributes ~0 to that correlation.
enum ChipSequence {
    static func generate(length: Int, seed: UInt64) -> [Int8] {
        var chips = (0..<length).map { $0 % 2 == 0 ? Int8(1) : Int8(-1) }
        var rng = SplitMix64(seed: seed)
        chips.shuffle(using: &rng)
        return chips
    }
}
