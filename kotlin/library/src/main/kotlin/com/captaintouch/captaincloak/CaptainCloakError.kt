package com.captaintouch.captaincloak

// Every case is a `class`, not an `object` — a singleton exception instance would only capture
// its stack trace once, at first construction, making every later throw of it misleading.
public sealed class CaptainCloakError(message: String) : RuntimeException(message) {
    /** The message (plus header) needs more bit-carrying blocks than the image has. */
    public class PayloadTooLargeForImage(public val requiredBits: Int, public val availableBits: Int) :
        CaptainCloakError("Message needs $requiredBits bits but the image only has room for $availableBits.")

    /** The image doesn't start with CaptainCloak's magic marker, so it likely carries no payload. */
    public class NoHiddenPayloadFound :
        CaptainCloakError("No CaptainCloak payload was found in this image.")

    /** A payload marker was found but its declared length didn't fit, or its bytes weren't valid UTF-8. */
    public class CorruptedPayload :
        CaptainCloakError("A payload marker was found but its contents were corrupted.")
}
