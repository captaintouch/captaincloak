package com.captaintouch.captaincloak

/**
 * A width x height image as ARGB_8888-packed pixels (`0xAARRGGBB` per element, row-major, one Int
 * per pixel) — the same layout `android.graphics.Bitmap.getPixels`/`setPixels` use, so bridging
 * to/from an Android `Bitmap` is a single call each way (see the demo app for that adapter). This
 * library has no Android dependency itself, so it builds and tests on a plain JVM.
 */
public class ArgbImage(public val width: Int, public val height: Int, public val pixels: IntArray) {
    init {
        require(pixels.size == width * height) {
            "pixels.size (${pixels.size}) must equal width * height ($width * $height = ${width * height})"
        }
    }
}
