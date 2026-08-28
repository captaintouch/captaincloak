import Foundation

public enum CaptainCloakError: Error, Equatable {
    /// The message (plus header) needs more bits than the image has channels to carry.
    case payloadTooLargeForImage(requiredBits: Int, availableBits: Int)
    /// The image's pixel buffer could not be read or written.
    case imageProcessingFailed
    /// The image does not start with CaptainCloak's magic marker, so it likely carries no hidden payload.
    case noHiddenPayloadFound
    /// A payload was found but its declared length didn't fit the image, or its bytes weren't valid UTF-8.
    case corruptedPayload
}

extension CaptainCloakError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case let .payloadTooLargeForImage(required, available):
            return "Message needs \(required) bits but the image only has room for \(available)."
        case .imageProcessingFailed:
            return "Could not read or write the image's pixel buffer."
        case .noHiddenPayloadFound:
            return "No CaptainCloak payload was found in this image."
        case .corruptedPayload:
            return "A payload marker was found but its contents were corrupted."
        }
    }
}
