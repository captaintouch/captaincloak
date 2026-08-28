package com.captaintouch.captaincloak

/**
 * A grid of non-overlapping, fixed-size square blocks tiling the top-left
 * `blocksPerRow * blockSize` by `blocksPerColumn * blockSize` region of an image. Any leftover
 * pixels along the right/bottom edges (when the image's dimensions aren't an exact multiple of
 * `blockSize`) fall outside every block and are left untouched.
 */
internal class BlockGrid(private val imageWidth: Int, imageHeight: Int, private val blockSize: Int) {
    val blocksPerRow: Int = imageWidth / blockSize
    val blocksPerColumn: Int = imageHeight / blockSize
    val blockCount: Int = blocksPerRow * blocksPerColumn
    val pixelsPerBlock: Int = blockSize * blockSize

    /**
     * Pixel indices (into a row-major `imageWidth`-wide buffer) covered by `blockIndex`, in a
     * fixed order — the same order every time, which is what lets a chip sequence generated for
     * this block line up identically between encode and decode.
     */
    fun pixelIndices(blockIndex: Int): IntArray {
        val blockRow = blockIndex / blocksPerRow
        val blockCol = blockIndex % blocksPerRow
        val originX = blockCol * blockSize
        val originY = blockRow * blockSize

        val indices = IntArray(pixelsPerBlock)
        var i = 0
        for (dy in 0 until blockSize) {
            val rowStart = (originY + dy) * imageWidth + originX
            for (dx in 0 until blockSize) {
                indices[i] = rowStart + dx
                i += 1
            }
        }
        return indices
    }
}
