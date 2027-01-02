# Security Model

Arrayed holds credentials that can control someone's server and shows data that reveals a lot about its owner's infrastructure. These are the design principles, how they are enforced, and how they are tested. "Enforced" names a mechanism in the code or CI; "rule" means it is enforced by review.

Sensitive data includes credentials (API keys, custom header values, passwords, tokens), server addresses (URLs, host names, IP addresses, ports, VPN addresses, domains), names (servers, users, shares, disks, containers, images, stacks, VMs), serial numbers, notification contents, logs, diagnostics, hardware and network details, certificate fingerprints, and anything derived from them.

| Principle | How | Tested by |
| --- | --- | --- |
| **No unconfirmed server changes.** Every mutation needs an explicit user action and, if disruptive, a confirmation. No mutations in the background, on launch, from previews, from notifications, or as retries. | Enforced: separate query and mutation types; mutations only via non-copyable, single-use `ConfirmedMutation`; document kind check; `confirm()` allowed in one file only (`check-sources.sh`). | `MutationConfirmationTests` |
| **Least privilege on the server.** Only the official Unraid API; minimum key permissions per feature; read-only setup possible; missing permissions degrade gracefully. | Rule; permissions documented in [unraid-api.md](unraid-api.md). `FORBIDDEN` maps to `permissionDenied`. | `UnraidClientTests` |
| **Credentials stay in the Keychain.** Never in `UserDefaults`, files, databases, URLs, logs, the clipboard, or shared containers. Sent only to the configured server. | Enforced: `ServerProfileStore` writes only to the Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, no sync) and binds credentials to the address they were entered for; credential types are redacted; redirects are refused; `SecretField` keeps iOS from offering them to the Passwords app; `check-sources.sh` allows Keychain calls in one file only and flags credentials in `UserDefaults`. | `ServerProfileStoreTests`, `KeychainTests`, `CustomHeaderTests`, `RedactionTests`, `URLSessionTransportTests`, `DemoModeUITests` |
| **Transport security.** HTTPS by default; plain HTTP only with explicit per-server opt-in; no global ATS exceptions; self-signed certificates only when pinned per server. | Enforced: `ServerSessionDelegate` accepts what the system trusts, or exactly the pinned certificate, before the key is sent; `ServerEndpoint` rejects `http` without `.plainHTTPAcknowledged`, user info, queries, and fragments; `ServerSetupModel` offers both exceptions only for addresses that `LocalNetwork` counts as local; `check-sources.sh` rejects `NSAllowsArbitraryLoads`. | `CertificatePinningTests`, `RedactionTests.endpointValidation`, `LocalNetworkTests`, `ServerSetupModelTests` |
| **Server data is untrusted.** Typed decoding, size, string, and list limits, unknown enum values tolerated, text shown verbatim, no web views, URLs opened only on tap. | Enforced: `ResponseLimits`, `ServerText`, `BoundedList`, `UnknownCaseDecodable`, `ServerTextLabel`; `check-sources.sh` rejects `WKWebView`. | `UnraidClientTests`, `URLSessionTransportTests` |
| **Only the user's server.** No telemetry, analytics, crash-reporting SDKs, remote configuration, ads, tracking, fonts, CDNs, or update checks. Container icons only after an explicit opt-in. | Enforced in part: `URLSession` exists only in `URLSessionTransport`, which talks only to the configured endpoint. No dependencies. The privacy manifest declares no tracking and no collected data; `check-sources.sh` flags APIs that need a reason in it. | `URLSessionTransportTests` |
| **No leaks.** No sensitive data in logs, errors, descriptions, crash reports, Spotlight, Handoff, App Intents donations, snapshots, or screenshots. | Enforced: redacted descriptions, data-free errors, `ArrayedLog` accepts static strings only; `check-sources.sh` rejects `print`, `NSLog`, `os_log`, and `Logger` elsewhere. | `RedactionTests` |
| **Data at rest.** Caches use `NSFileProtectionComplete`, are excluded from backups, and are removed with the server. | Rule; arrives with caching. | — |
| **App lock.** LocalAuthentication backed by Keychain access control, not only UI state; no bypass on failure or cancellation. | Enforced: while locked, `ServerProfileStore` hands out nothing and the Keychain opens credentials only with a check of the device owner (`kSecAccessControl`); `AppLock` drops clients and data when the app goes to the background; a window above all others covers the app and its picture in the app switcher. | `AppLockTests` (package and app) |
| **Demo mode.** Fully offline, synthetic, clearly labeled, never mixed with real servers. | Enforced: `DemoTransport` has no networking (`check-sources.sh`). Actions change only its synthetic answers, in memory. | `DemoTransportTests`, `DemoModeUITests` |
| **Honest claims and naming.** No overstated security claims; no implied affiliation with Lime Technology; no Unraid logos. | Rule; non-affiliation notice in the README and app. | — |
| **Dependencies.** Apple frameworks only, unless approved; pinned exactly; no binaries or build plugins. | Rule; CI tools are pinned and checksum-verified. | — |
| **Tests never touch real servers.** Mocks and synthetic fixtures only. | Enforced: `MockURLProtocol` fails requests without a stub. | `URLSessionTransportTests.noNetworkWithoutStub` |

## Certificates and plain HTTP

- **Trusted certificates** work without any setting. This includes certificates the user installed and trusted in the device settings.
- **Self-signed certificates** are refused until the user turns them on for one server and confirms the SHA-256 fingerprint. From then on exactly that certificate is accepted for that server. A pin replaces the system's checks, so expiry and host name no longer matter for it.
- **A changed certificate** blocks the connection, even if the system trusts the new one. It is never adopted automatically; the user has to confirm the new fingerprint.
- **Plain HTTP** needs its own opt-in per server. The API key then travels unencrypted. The list of servers therefore does not check whether such a server answers unless it is open.
- **Local network only.** The app sets `NSAllowsLocalNetworking` and no other ATS exception. iOS therefore blocks self-signed certificates and plain HTTP for regular domain names, whatever the user chose in the app. Such servers need a trusted certificate. For public IP addresses, which iOS would allow, the app itself refuses both.

## Stored servers

- **What is stored:** name, address, transport security, certificate pin, API key, and custom headers of each server, which one was opened last, and which one opens at launch, only in the Keychain of this device.
- **Removing a server** deletes all of it.
- **Deleting the app** does not delete Keychain items; iOS keeps them. Arrayed deletes them the first time it is opened after being installed again. Until then they stay on the device, readable only by Arrayed and only while the device is unlocked. To leave nothing behind, remove the servers in the app before deleting it.
- **Backups:** the items cannot be restored to another device, so servers have to be added again there.

## App lock

- **Off by default.** The switch is in the list of servers. Turning it on or off needs Face ID, Touch ID, or the device passcode.
- **When it locks:** as soon as the app is in the background, and at every launch. On an iPad it stays open while one of its windows is in front.
- **What it protects:** API keys and custom headers. iOS opens them only after the check, so getting around the lock screen would not reveal them. Names and addresses of servers are hidden by the app, but their Keychain items do not need the check.
- **What it does not do:** anyone who knows the device passcode can open the app. The demo server is locked too, but has nothing to protect.

## Reporting

Vulnerabilities are reported privately as described in [SECURITY.md](../SECURITY.md), never in issues, pull requests, commits, or code comments.
