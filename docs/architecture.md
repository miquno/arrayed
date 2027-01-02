# Architecture

Arrayed is a SwiftUI app for iPhone and iPad with three local Swift packages. The structure keeps the core rules hard to break: one way to talk to a server, separate types for reading and changing server state, and no server data in logs or errors.

## Modules

| Module | Contains | Must not contain |
| --- | --- | --- |
| `Arrayed` (app target) | App entry point, features (`Features/`), shared UI (`DesignSystem/`), resources | Networking code, `URLSession`, raw response parsing |
| `UnraidAPI` (package) | Transport protocol and `URLSessionTransport`, operation types, `UnraidClient`, confirmation tokens, response limits, untrusted-data types (`ServerText`, `BoundedList`, `UnknownCaseDecodable`), `ArrayedLog` | UI, Keychain access, persistence |
| `ArrayedDemo` (package) | `DemoTransport` and synthetic JSON fixtures | Any networking API |
| `ArrayedSecurity` (package) | `ServerProfileStore`, server profiles and credentials, Keychain access | UI, networking code |

`scripts/check-sources.sh` enforces the boundaries that access control cannot: `URLSession` only in `URLSessionTransport`, no networking in `ArrayedDemo`, Keychain access and `LocalAuthentication` only in `ArrayedSecurity`, `Logger` only in `ArrayedLog`, no `print`, no API that needs a reason in the privacy manifest, and `confirm()` only in the confirmation flow.

## Transport

All server traffic goes through `UnraidTransport`:

```swift
public protocol UnraidTransport: Sendable {
    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse
}
```

`URLSessionTransport` is the implementation for real servers:

- ephemeral `URLSessionConfiguration`: no cookies, no URL cache, no credential storage, TLS 1.2 or later, request and resource timeouts;
- one `POST` to `<base>/graphql` with the key in the `x-api-key` header and the server's custom headers, if it has any;
- certificates checked by `ServerSessionDelegate` during the TLS handshake, before the key is sent: the system decides, or, if the user pinned a certificate for this server, exactly that certificate is accepted;
- a refused certificate available as `rejectedCertificate`, so the app can show its fingerprint and ask the user; errors never carry it;
- every redirect refused (`ServerSessionDelegate`) and every `3xx` response treated as an error, so the key never travels to another origin;
- the response body streamed and cut off as soon as it exceeds the request's size limit;
- no retries.

`GraphQLRequest` has no public initializer; only `UnraidClient` creates requests.

## Queries and mutations

Operations are types with a fixed GraphQL document, typed variables, and a typed response.

- `QueryOperation`: reads state. `UnraidClient.send(_:)` sends it.
- `MutationOperation`: changes state and carries a `ConfirmationSummary` (title, message, button, impact).

The client checks every document before sending: a query document must not contain a mutation or subscription, and a mutation document must start with `mutation`. A query type that hides a mutation fails with `operationKindMismatch` before anything is sent.

A mutation can only be sent like this:

```swift
let pending = client.prepare(mutation)        // PendingMutation: nothing is sent
// The confirmation flow shows pending.summary; only when the user confirms:
let confirmed = pending.confirm()              // ConfirmedMutation: single-use token
let result = try await client.perform(confirmed)
```

- `PendingMutation` and `ConfirmedMutation` have only `package` initializers, so the app cannot create them except through `prepare(_:)` and `confirm()`.
- Both types are non-copyable (`~Copyable`). `confirm()` consumes the pending mutation, and `perform(_:)` consumes the token: one confirmation sends at most one request. A retry needs a new confirmation.
- Swift's access control cannot stop app code from calling `confirm()` directly. CI therefore allows `confirm()` only in `Arrayed/DesignSystem/MutationConfirmation.swift`, the single confirmation flow that arrives with the first mutation feature.

Tests: `MutationConfirmationTests` in the `UnraidAPI` package.

## Untrusted responses

Every response is attacker-controlled. `UnraidClient` applies `ResponseLimits` (default: 4 MiB body, 4096 characters per string, 2000 elements per list):

- the body size is checked by the transport while streaming and again before decoding;
- responses decode only into typed `Decodable` models;
- `ServerText` truncates strings and removes control characters and bidirectional overrides;
- `BoundedList` rejects lists above the limit;
- `UnknownCaseDecodable` maps unknown enum values to `.unknown` instead of failing;
- GraphQL error messages are never decoded; only error codes are read (`UNAUTHENTICATED`, `FORBIDDEN`);
- decoding errors become `UnraidAPIError.decoding` and never echo the body.

## No leaks by design

- `APICredential`, `CustomHeader`, `ServerEndpoint`, `ServerProfile`, `ServerSecrets`, `CertificateFingerprint`, `ServerText`, `BoundedList`, `TransportResponse`, and response models have redacted `description`, `debugDescription`, and reflection.
- `UnraidAPIError` cases carry no URLs, hosts, keys, server text, or bodies. `URLError` values are mapped to data-free cases, dropping their failing URL.
- `ArrayedLog` is the only logging entry point. It accepts static messages and `UnraidAPIError.logCode` values only.

Tests: `RedactionTests`.

## Demo server

`DemoTransport` implements `UnraidTransport` with JSON fixtures named after the operation (`Fixtures/<operationName>.json`, followed by the `type` variable if the query has one). `DemoScenario` selects a healthy server (`standard`, used by demo mode), a new one without content (`empty`), or one with problems, very long names, and unknown values (`unusual`). The last two are for design, previews, and tests; their fixtures live in a folder of the same name and fall back to the standard ones. Actions change only what this demo server answers from then on, in memory, so that they can be tried without a server. Unknown operations are refused, and there is no networking code. The app's demo entry uses the real `UnraidClient` with `DemoTransport`, so demo mode exercises the same decoding and limits as a real server. Demo mode is clearly labeled in the UI.

## Server profiles and credentials

`ServerProfileStore` keeps the servers the user added. Everything is in the Keychain, readable only while the device is unlocked, never synced, and never moved to another device. Nothing about a server is written to files or `UserDefaults`.

- Each server has two items: the profile (name, address, transport security, certificate pin) and the credentials (API key, custom headers). Listing servers does not load any credentials; `endpoint(for:)` loads them when a connection is about to be made.
- An item of its own says which server was opened last, so that it opens again at the next launch. It goes away with that server.
- The credentials are stored together with the address they were entered for, and are refused for any other address.
- A stored server that is damaged or not understood is reported as unreadable. It never falls back to weaker transport security, and it can be removed.
- `remove(_:)` deletes the credentials first, then the profile with its pin. A failure is reported, and the server stays in the list until it is gone completely. Caches will be removed here too, once they exist.
- The Keychain keeps an app's items when the app is deleted. `InstallationMarker`, an empty file in the app's folder, tells a new installation from an existing one: if it is missing, `prepare()` deletes all stored servers before anything is read or saved. The app calls it at launch.

`CustomHeader` is a header for a reverse proxy. Headers that Arrayed or the system sets, such as `Host`, `Cookie`, and `x-api-key`, are rejected.

Tests: `ServerProfileStoreTests` in the package, with memory instead of the Keychain; `KeychainTests` in the app's tests, because the Keychain needs an app.

## State and navigation

Features use `@Observable` models on the main actor. Views are plain SwiftUI.

`QueryModel` keeps the latest answer to one query and its last error. `ServerData` holds one model per query for the open server, so all sections show the same data without asking twice. Everything stays in memory only.

- `keepsUpdated(_:every:)` loads while a view is on screen, and never in the background. A recent answer is not loaded again when the user returns to a section.
- Low Power Mode makes the intervals three times longer. After an error the next request waits at least 15 seconds, or 60 if the server limits the rate. Errors that only the user can solve, such as a revoked key, stop the updates.
- An answer that equals the last one does not redraw anything.
- `QueryContent` shows the answer, a loading state, or the error. An older answer stays visible with a notice while the server does not respond.

Tests: `QueryModelTests`.

`AppModel` decides what a window shows: the start screen without servers, or the open server as a `Session` with its `UnraidClient`. The demo server is a session of its own and is never opened as a fallback for a real server. At launch it opens the server that was open last, or else the first one by name. The list of servers asks each one for its versions when it appears, with `AppModel.status(of:)`, to show which of them answer.

`SectionsView` shows the sections of a session as tabs, with a sidebar on iPad and a `NavigationStack` in each. Opening a server creates a new `Session` and rebuilds all sections, so no data of one server remains on the screen of another. `UnfinishedView` stands in for sections that are not built yet.

`DashboardView` sums up the sections in tiles. Each tile reads only its own `QueryModel`, so the processor load, which is read every 5 seconds, does not redraw the others. A tile disappears if the API key may not read its section. `ColumnsLayout` places the tiles in as many columns as fit.

### Texts

All texts are literals in SwiftUI views or `LocalizedStringKey` values, so the compiler lists them and `Localizable.xcstrings` holds their translations. Text from a server is never a key: it is shown with `Text(verbatim:)` or `ServerTextLabel`.

### Adding and changing servers

`ServerSetupModel` holds the input, runs the `ConnectionTest`, and saves the result. Only the candidate that was tested can be saved; the one exception is a new name for a stored server, which also keeps an open connection as it is.

- `ServerAddress` adds `https` if no scheme was typed and removes the page of an address copied from the web interface.
- The form refuses plain HTTP without the switch, and for any address that `LocalNetwork` does not count as local. iOS would also allow it for public IP addresses.
- A self-signed certificate ends the first test before anything is sent. The user compares its fingerprint, and the test starts again with the certificate pinned. The confirmation counts only for this host and port.
- Stored credentials are never shown: the form knows only the names of the headers. They are reused for the stored address; any other address needs them to be entered again.
- `SecretField` is the input for keys and header values. It holds the text only while the user types. Otherwise iOS would offer to save it as a password, and the Passwords app can sync it to other devices.
- `SetupFailure` turns each failure into a title, things to check, and two ways on.

Tests: `ServerSetupModelTests`, `AppModelTests`, and `LocalNetworkTests`.

## Planned boundaries

These arrive through their own issues; none exists yet.

- **App lock:** in `ArrayedSecurity`, the only module that may import `LocalAuthentication`.
- **Widgets:** read-only, through a shared container that holds only what the widget displays, never credentials.
- **Mac app:** Arrayed comes to Macs with Apple silicon as the iPad app. That needs no second target, no extra code, and no separate review. Mac Catalyst also compiles without changes, but it would be one more version to test. All packages already run on macOS, so a native app stays possible; only a few iOS-only modifiers in the views are in its way. Before the iPad app is offered on the Mac, somebody has to try it there, above all the Keychain and the permission for the local network.
