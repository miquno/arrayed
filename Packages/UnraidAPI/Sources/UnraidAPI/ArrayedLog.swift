import os

/// The only logging entry point in Arrayed.
///
/// Messages are static strings. Errors are logged by their data-free ``UnraidAPIError/logCode``. There is
/// deliberately no way to log a dynamic string, so server names, hosts, and keys cannot reach the log.
public struct ArrayedLog: Sendable {
    private let logger: Logger

    public init(category: StaticString) {
        logger = Logger(subsystem: "com.miquno.arrayed", category: "\(category)")
    }

    public func notice(_ message: StaticString) {
        logger.notice("\(message, privacy: .public)")
    }

    public func failure(_ message: StaticString, _ error: UnraidAPIError) {
        logger.error("\(message, privacy: .public): \(error.logCode, privacy: .public)")
    }
}
