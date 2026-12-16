import Foundation

/// Upper bounds for data from a server. Every server response is untrusted.
public struct ResponseLimits: Sendable, Equatable {
    /// The largest response body accepted, checked before decoding.
    public var maxResponseBytes: Int
    /// The longest ``ServerText`` kept; longer text is truncated.
    public var maxStringLength: Int
    /// The most elements a ``BoundedList`` accepts; longer lists fail with ``UnraidAPIError/limitExceeded``.
    public var maxListCount: Int

    public init(maxResponseBytes: Int, maxStringLength: Int, maxListCount: Int) {
        self.maxResponseBytes = maxResponseBytes
        self.maxStringLength = maxStringLength
        self.maxListCount = maxListCount
    }

    public static let standard = ResponseLimits(
        maxResponseBytes: 4 * 1024 * 1024,
        maxStringLength: 4096,
        maxListCount: 2000
    )
}

extension CodingUserInfoKey {
    static let responseLimits = CodingUserInfoKey(rawValue: "com.miquno.arrayed.responseLimits")
}

extension Decoder {
    var responseLimits: ResponseLimits {
        guard let key = CodingUserInfoKey.responseLimits else { return .standard }
        return userInfo[key] as? ResponseLimits ?? .standard
    }
}

/// Thrown while decoding when a list exceeds its limit.
struct ListLimitExceeded: Error {}
