# Contributing to Arrayed

Thank you for your interest in Arrayed. This guide explains how changes are made. Arrayed holds credentials that can control someone's server, so security, privacy, and the safety of the user's server come before features and polish. When in doubt, choose the more conservative option.

Security vulnerabilities are never reported in public. See [SECURITY.md](SECURITY.md).

## Workflow

1. **Issue first.** Every change starts with an issue: bug report, feature request, design proposal, or task. For larger work, wait for agreement on the issue before you start.
2. **Branch** from `main`, named `<type>/<issue>-<short-description>`, for example `fix/42-container-list-crash` or `feature/17-docker-actions`. Types: `fix`, `feature`, `chore`, `refactor`, `docs`, `ci`, `build`, `test`, `perf`, `design`.
3. **Commit** using [Conventional Commits](https://www.conventionalcommits.org/) in English and the imperative mood, with a scope where useful: `feat(docker): add restart action`, `fix(api): reject oversized lists`, `ci: pin XcodeGen`.
4. **Open a pull request** using the template. The title is a Conventional Commit; it becomes the squash commit message. Link the issue with `Fixes #<n>` (bugs) or `Closes #<n>` (features and tasks).
5. **CI must be green.** The required checks are `lint`, `unit-tests`, and `ui-tests`.
6. **Merge:** squash merge only, linear history. Head branches are deleted after merge.

Every pull request fills in the security and privacy checklist and includes screenshots from the demo server for every visible change.

## Design process

UI proposals start with a design issue that shows several alternative mockups (usually three to five) before any implementation. The chosen variant is implemented in a separate pull request that references the design issue. See [docs/design-process.md](docs/design-process.md).

## Rules for code

These rules are part of the security model ([docs/security-model.md](docs/security-model.md)); CI enforces some of them.

**Server safety**

- Nothing changes server state without an explicit user action. Disruptive or destructive actions need a confirmation dialog.
- Mutations go only through `UnraidClient.prepare(_:)`, the app's confirmation flow, and `UnraidClient.perform(_:)`. Never send them automatically, in the background, on launch, from previews, or from notifications, and never retry them.
- Widgets, Shortcuts, App Intents, Siri, and Live Activities stay read-only unless an approved issue says otherwise.
- Use only the official, documented Unraid API. No web interface scraping, undocumented endpoints, SSH, root passwords, or server plugins. Request the minimum API key permissions and degrade gracefully when one is missing.

**Credentials and privacy**

- API keys and custom header values live only in the Keychain, never in `UserDefaults`, files, databases, URLs, logs, the clipboard, or shared containers.
- Arrayed talks only to servers the user configured. No telemetry, analytics, crash-reporting SDKs, remote configuration, ads, third-party fonts, or CDNs.
- Never put server data, hosts, or keys into `print`, logs, assertions, error messages, `description` output, or screenshots. Log only through `ArrayedLog`, which accepts static messages and data-free error codes.

**Untrusted server data**

- Decode responses into typed models. Use `ServerText` for server strings, `BoundedList` for server lists, and `UnknownCaseDecodable` for server enums.
- Show server text with `ServerTextLabel` or `Text(verbatim:)`, never as Markdown, HTML, or tappable links. No `WKWebView` for server content.
- Open URLs from the server only on an explicit tap, only `http` and `https`, and only in the system browser or `SFSafariViewController`.

**Transport**

- All networking goes through `UnraidTransport`. HTTPS by default; plain HTTP only after an explicit per-server opt-in. No global ATS exceptions, no disabled certificate validation, no redirects.

**Swift**

- Swift 6 language mode with complete strict concurrency. Warnings are errors in CI.
- No force unwraps, `try!`, or implicitly unwrapped optionals outside tests.
- Format with `scripts/format.sh`; `scripts/lint.sh` must pass.
- `project.yml` is the source of truth for the Xcode project. After adding, moving, or removing files, run `xcodegen generate` and commit the updated project.

**Dependencies**

- Apple frameworks only. A new dependency needs a strong justification and the maintainer's approval in an issue first; approved dependencies are pinned to an exact version, without binary frameworks or build plugins.

## Tests

- Tests never contact a real server and never use real API keys. Use the demo server, `StubTransport`, `MockURLProtocol`, which fails any request it was not told to expect, or `LoopbackTLSServer` on `127.0.0.1` for certificate checks.
- Fixtures use obviously fake data: hosts like `tower.example` or addresses from `192.0.2.0/24`, keys like `test-key-0000-not-real`, container names like `media-server` or `notes`.
- A fixture derived from a real API response must be fully anonymized (names, hosts, addresses, serial numbers, keys, paths) before it is committed, and the pull request must say so.
- UI tests and screenshots use demo mode only.
- Commands: [docs/development.md](docs/development.md).

## Localization

User-facing strings live in the String Catalog (`Arrayed/Resources/Localizable.xcstrings`). Write them as string literals in SwiftUI so they are extracted automatically, and keep server text out of the catalog. English is the source language, and every string also needs a German translation; CI fails without it. German texts address the user with "du" and stay as short as the English ones. Further languages arrive through their own issue. Commands: [docs/development.md](docs/development.md#texts-and-translations).

## Reviews

The maintainer reviews every pull request. Reviews check the security and privacy checklist, tests, screenshots, and the rules above. Please keep pull requests small and focused on one issue.
