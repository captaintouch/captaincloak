package com.captaintouch.captaincloak

/**
 * Public entry point for hiding and recovering a string in an image's pixels.
 *
 * Uses block-based spread-spectrum embedding (see [SpreadSpectrumSteganography]): it survives
 * JPEG re-compression and mild resizing. It does not yet correct for the perspective distortion a
 * photographed screen introduces.
 */
public object CaptainCloak {
    /**
     * @param seed Determines which blocks carry the payload and their embedding pattern. Decode
     *   must use the same seed (and [parameters]) as encode for a given image; it's for
     *   scattering the payload, not for secrecy.
     */
    public fun hide(
        message: String,
        image: ArgbImage,
        seed: Long = SpreadSpectrumSteganography.DEFAULT_SEED,
        parameters: SpreadSpectrumSteganography.Parameters = SpreadSpectrumSteganography.Parameters()
    ): ArgbImage = SpreadSpectrumSteganography.encode(message, image, seed, parameters)

    public fun reveal(
        image: ArgbImage,
        seed: Long = SpreadSpectrumSteganography.DEFAULT_SEED,
        parameters: SpreadSpectrumSteganography.Parameters = SpreadSpectrumSteganography.Parameters()
    ): String = SpreadSpectrumSteganography.decode(image, seed, parameters)
}
