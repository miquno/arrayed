import UnraidAPI

/// Every failure of ``ServerProfileStore``. Cases carry no server data.
public enum ServerStoreError: Error, Sendable, Equatable {
    /// The name is empty or too long.
    case invalidName
    /// The address or its transport security is not acceptable.
    case invalidAddress(UnraidAPIError)
    /// The API key cannot be sent as a header.
    case invalidAPIKey
    /// A custom header cannot be sent, is reserved, or appears twice, or there are too many.
    case invalidHeaders
    /// There is no server with this identifier.
    case notFound
    /// The stored server or its credentials are missing, damaged, or do not belong together. The user has to
    /// enter them again.
    case unreadable
    /// The app lock is on and was not opened.
    case locked
    /// The device is locked, so the Keychain is not available.
    case deviceLocked
    /// The Keychain reported another failure.
    case keychain(Int32)
    /// The app's own folder could not be used.
    case storageUnavailable
}
