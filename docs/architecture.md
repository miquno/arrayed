# Architecture

Arrayed is a SwiftUI app for iPhone and iPad with two local Swift packages. The structure keeps the core rules hard to break: one way to talk to a server, separate types for reading and changing server state, and no server data in logs or errors.

## Modules

| Module | Contains | Must not contain |
| --- | --- | --- |
| `Arrayed` (app target) | App entry point, features (`Features/`), shared UI (`DesignSystem/`), resources | Networking code, `URLSession`, raw response parsing |
| `UnraidAPI` (package) | Transport protocol and `URLSessionTransport`, operation types, `UnraidClient`, confirmation tokens, response limits, untrusted-data types (`ServerText`, `BoundedList`, `UnknownCaseDecodable`), `ArrayedLog` | UI, Keychain access, persistence |
| `ArrayedDemo` (package) | `DemoTransport` and synthetic JSON fixtures | Any networking API |

`scripts/check-sources.sh` enforces the boundaries that access control cannot: `URLSession` only in `URLSessionTransport`, no networking in `ArrayedDemo`, `Logger` only in `ArrayedLog`, no `print`, and `confirm()` only in the confirmation flow.

## Transport

All server traffic goes through `UnraidTransport`:

```swift
public protocol UnraidTransport: Sendable {
    func send(_ request: GraphQLRequest) async throws(UnraidAPIError) -> TransportResponse
}
```

`URLSessionTransport` is the implementation for real servers:

- ephemeral `URLSessionConfiguration`: no cookies, no URL cache, no credential storage, TLS 1.2 or later, request and resource timeouts;
- one `POST` to `<base>/graphql` with the key in the `x-api-key` header;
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

- `APICredential`, `ServerEndpoint`, `CertificateFingerprint`, `ServerText`, `BoundedList`, `TransportResponse`, and response models have redacted `description`, `debugDescription`, and reflection.
- `UnraidAPIError` cases carry no URLs, hosts, keys, server text, or bodies. `URLError` values are mapped to data-free cases, dropping their failing URL.
- `ArrayedLog` is the only logging entry point. It accepts static messages and `UnraidAPIError.logCode` values only.

Tests: `RedactionTests`.

## Demo server

`DemoTransport` implements `UnraidTransport` with JSON fixtures named after the operation (`Fixtures/<operationName>.json`, followed by the `type` variable if the query has one). `DemoScenario` selects a healthy server (`standard`, used by demo mode), a new one without content (`empty`), or one with problems, very long names, and unknown values (`unusual`). The last two are for design, previews, and tests; their fixtures live in a folder of the same name and fall back to the standard ones. The demo server refuses every mutation and unknown operation and has no networking code. The app's demo entry uses the real `UnraidClient` with `DemoTransport`, so demo mode exercises the same decoding and limits as a real server. Demo mode is clearly labeled in the UI.

## State and navigation

Features use `@Observable` models on the main actor that own an `UnraidClient` and expose a state enum (`idle`, `loading`, `loaded`, `failed`). Views are plain SwiftUI. Navigation is a `NavigationStack` placeholder; the real app shell is designed through the design process.

## Planned boundaries

These arrive through their own issues; none exists yet.

- **Keychain and server profiles:** a separate package (`ArrayedSecurity`) that alone may access the Keychain and import `LocalAuthentication`. (`UnraidAPI` imports `Security` only to read TLS certificates.) It stores keys and header values with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, without iCloud sync, and removes keys, pins, and caches when a server is removed.
- **Widgets:** read-only, through a shared container that holds only what the widget displays, never credentials.
- **Mac app:** decided in its own issue.
