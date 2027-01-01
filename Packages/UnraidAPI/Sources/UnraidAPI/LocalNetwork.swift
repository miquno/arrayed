import Darwin
import Foundation

/// Tells addresses in the user's own network from addresses on the internet.
///
/// Arrayed offers plain HTTP and self-signed certificates only for local addresses. iOS draws the same line for
/// names, but it would also allow public IP addresses.
public enum LocalNetwork {
    /// Whether `address` is a private IP address, a name ending in `.local`, or a name without a domain.
    ///
    /// The shared address space (`100.64.0.0/10`), which VPNs such as Tailscale use, counts as local.
    public static func contains(_ address: URL) -> Bool {
        guard let host = address.host(percentEncoded: false) else { return false }
        return contains(host: host)
    }

    static func contains(host: String) -> Bool {
        let bare = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        // An IPv6 address can name the network interface after a percent sign.
        let address = String(bare.prefix { $0 != "%" })
        if let bytes = bytes(of: address, family: AF_INET, count: 4) {
            return isLocal(ipv4: bytes)
        }
        if let bytes = bytes(of: address, family: AF_INET6, count: 16) {
            return isLocal(ipv6: bytes)
        }
        return isLocal(name: bare)
    }

    private static func isLocal(ipv4 bytes: [UInt8]) -> Bool {
        switch (bytes[0], bytes[1]) {
        case (10, _), (127, _), (192, 168), (169, 254), (172, 16...31), (100, 64...127): true
        default: false
        }
    }

    private static func isLocal(ipv6 bytes: [UInt8]) -> Bool {
        let isMappedIPv4 = bytes.prefix(10).allSatisfy { $0 == 0 } && bytes[10] == 0xFF && bytes[11] == 0xFF
        if isMappedIPv4 { return isLocal(ipv4: Array(bytes.suffix(4))) }
        let isLoopback = bytes.dropLast().allSatisfy { $0 == 0 } && bytes[15] == 1
        let isUniqueLocal = bytes[0] & 0xFE == 0xFC
        let isLinkLocal = bytes[0] == 0xFE && bytes[1] & 0xC0 == 0x80
        return isLoopback || isUniqueLocal || isLinkLocal
    }

    private static func isLocal(name: String) -> Bool {
        let labels = (name.hasSuffix(".") ? name.dropLast() : name[...]).split(
            separator: ".", omittingEmptySubsequences: false)
        guard let last = labels.last, labels.allSatisfy({ !$0.isEmpty }) else { return false }
        if labels.count > 1 { return last == "local" }
        // A plain number, decimal or hexadecimal, is another way to write an IP address.
        return last.first?.isLetter == true
    }

    private static func bytes(of text: String, family: Int32, count: Int) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: count)
        return inet_pton(family, text, &bytes) == 1 ? bytes : nil
    }
}
