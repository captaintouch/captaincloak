/// A grid of non-overlapping, fixed-size square blocks tiling the top-left
/// `blocksPerRow * blockSize` by `blocksPerColumn * blockSize` region of an image. Any leftover
/// pixels along the right/bottom edges (when the image's dimensions aren't an exact multiple of
/// `blockSize`) fall outside every block and are left untouched.
struct BlockGrid {
    let imageWidth: Int
    let blockSize: Int
    let blocksPerRow: Int
    let blocksPerColumn: Int

    init(imageWidth: Int, imageHeight: Int, blockSize: Int) {
        self.imageWidth = imageWidth
        self.blockSize = blockSize
        self.blocksPerRow = imageWidth / blockSize
        self.blocksPerColumn = imageHeight / blockSize
    }

    var blockCount: Int { blocksPerRow * blocksPerColumn }
    var pixelsPerBlock: Int { blockSize * blockSize }

    /// Pixel indices (into a row-major `imageWidth`-wide buffer) covered by `blockIndex`, in a
    /// fixed order — the same order every time, which is what lets a chip sequence generated for
    /// this block line up identically between encode and decode.
    func pixelIndices(ofBlock blockIndex: Int) -> [Int] {
        let blockRow = blockIndex / blocksPerRow
        let blockCol = blockIndex % blocksPerRow
        let originX = blockCol * blockSize
        let originY = blockRow * blockSize

        var indices: [Int] = []
        indices.reserveCapacity(pixelsPerBlock)
        for dy in 0..<blockSize {
            let rowStart = (originY + dy) * imageWidth + originX
            for dx in 0..<blockSize {
                indices.append(rowStart + dx)
            }
        }
        return indices
    }
}
