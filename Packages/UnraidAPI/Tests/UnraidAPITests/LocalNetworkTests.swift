import Foundation
import Testing

@testable import UnraidAPI

@Suite("Local network")
struct LocalNetworkTests {
    @Test(
        "Private addresses and local names are local",
        arguments: [
            "http://10.0.0.5", "http://172.16.0.1", "http://172.31.255.254", "http://192.168.1.20:8080",
            "http://169.254.3.4", "http://127.0.0.1", "http://100.64.0.1", "http://100.127.255.254",
            "http://[::1]", "http://[fd12:3456::1]", "http://[fe80::1]", "http://[::ffff:192.168.1.20]",
            "https://tower.local", "https://TOWER.local.", "http://tower", "http://localhost/unraid",
        ]
    )
    func local(address: String) throws {
        #expect(LocalNetwork.contains(try #require(URL(string: address))))
    }

    @Test(
        "Public addresses, regular domains, and disguised IP addresses are not local",
        arguments: [
            "http://203.0.113.9", "http://172.32.0.1", "http://100.128.0.1", "http://192.169.0.1",
            "http://[2001:db8::1]", "http://[::ffff:203.0.113.9]", "https://tower.example",
            "https://local.example", "http://tower.local.example", "http://3405803785", "http://0xcb007109",
            "http://10.5", "http://.local", "mailto:tower.local",
        ]
    )
    func notLocal(address: String) throws {
        #expect(!LocalNetwork.contains(try #require(URL(string: address))))
    }
}
