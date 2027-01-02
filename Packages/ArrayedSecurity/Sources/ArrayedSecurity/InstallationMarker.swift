import Foundation

/// An empty file that tells a new installation from an existing one.
///
/// The Keychain keeps an app's items when the app is deleted, but the app's folder goes with it. If the file is
/// missing, any stored servers are left over from an earlier installation. The file is part of device backups on
/// purpose: a restored app keeps the servers that were restored with it.
struct InstallationMarker: Sendable {
    let url: URL

    static let standard = InstallationMarker(
        url: .applicationSupportDirectory.appending(path: "Arrayed/installed", directoryHint: .notDirectory)
    )

    /// `false` only if the file is known to be missing. Any other failure throws, so that a passing problem
    /// never looks like a new installation.
    func exists() throws(ServerStoreError) -> Bool {
        // A URL remembers its earlier answers, and a file that is gone must not count as present.
        var url = url
        url.removeAllCachedResourceValues()
        do {
            return try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true
        } catch CocoaError.fileReadNoSuchFile, CocoaError.fileNoSuchFile {
            return false
        } catch {
            throw .storageUnavailable
        }
    }

    func create() throws(ServerStoreError) {
        do {
            let folder = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // The file is empty, and it has to be visible while the device is locked.
            try Data().write(to: url, options: .noFileProtection)
        } catch {
            throw .storageUnavailable
        }
    }
}
