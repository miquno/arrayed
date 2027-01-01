# Development

## Requirements

- macOS with Xcode 27.2 or later (CI uses 27.2). Formatting uses the `swift-format` that ships with Xcode.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.46.0 or later (CI pins 2.46.0).
- An iPhone simulator; an iPad simulator for iPad renders.
- Optional: [actionlint](https://github.com/rhysd/actionlint) to check workflows locally.

## Setup

```bash
git clone https://github.com/miquno/arrayed.git
cd arrayed
xcodegen generate
open Arrayed.xcodeproj
```

Simulator builds need no signing settings. To run on a device, copy `BuildConfig.local.example.xcconfig` to `BuildConfig.local.xcconfig` (ignored by git) and set `DEVELOPMENT_TEAM`.

`project.yml` is the source of truth. After adding, moving, or removing files, run `xcodegen generate` and commit `Arrayed.xcodeproj` with your change. CI fails if the two differ.

## Build and test

Pick a simulator once per shell:

```bash
SIMULATOR=$(scripts/find-simulator.sh iPhone)
```

All tests (unit, package, and the demo-mode UI test):

```bash
xcodebuild test -project Arrayed.xcodeproj -scheme Arrayed -destination "id=$SIMULATOR"
```

Unit and package tests only, with warnings as errors as in CI:

```bash
xcodebuild test -project Arrayed.xcodeproj -scheme Arrayed -destination "id=$SIMULATOR" -skip-testing:ArrayedUITests SWIFT_TREAT_WARNINGS_AS_ERRORS=YES GCC_TREAT_WARNINGS_AS_ERRORS=YES
```

Demo-mode UI tests only:

```bash
xcodebuild test -project Arrayed.xcodeproj -scheme Arrayed -destination "id=$SIMULATOR" -only-testing:ArrayedUITests
```

Package tests on the Mac (fast, no simulator):

```bash
swift test --package-path Packages/UnraidAPI
swift test --package-path Packages/ArrayedDemo
swift test --package-path Packages/ArrayedSecurity
```

## Lint and format

```bash
scripts/format.sh
scripts/lint.sh
actionlint
```

`scripts/lint.sh` runs `swift-format lint --strict`, `scripts/check-sources.sh`, which enforces the project rules from [CONTRIBUTING.md](../CONTRIBUTING.md), and `scripts/check-translations.py`.

## Texts and translations

Xcode adds new texts to `Arrayed/Resources/Localizable.xcstrings` when it builds the app. Without the Xcode window, build on the command line and update the catalog from the result:

```bash
xcodebuild build -project Arrayed.xcodeproj -scheme Arrayed -destination "generic/platform=iOS Simulator" -derivedDataPath build/DerivedData
scripts/check-translations.py --update build/DerivedData
```

The script then lists the texts that still need a German translation. `InfoPlist.xcstrings` holds the texts that iOS shows for the app, such as the reason for using the local network.

## Render views

```bash
scripts/render-views.sh
```

Renders the app's views and any mocks in `scratch/mocks/` to PNG files under `scratch/renders/`, in German with `--language de`. See [scripts/README.md](../scripts/README.md) and [design-process.md](design-process.md).

## Test data and fixtures

- Tests never contact a real server. Use `StubTransport` for client logic, `MockURLProtocol` for the transport (it fails every request without a stub), `LoopbackTLSServer` for certificate checks (a real TLS handshake on `127.0.0.1` with throwaway certificates), and `DemoTransport` for app and UI tests.
- Fixtures contain synthetic data only: hosts like `tower.example`, addresses from `192.0.2.0/24`, keys like `test-key-0000-not-real`, container names like `media-server` or `notes`.
- Demo fixtures live in `Packages/ArrayedDemo/Sources/ArrayedDemo/Fixtures/<operationName>.json`, variants for a `DemoScenario` in `Fixtures/<scenario>/`. A new query needs a standard fixture.
- A fixture derived from a real API response must be fully anonymized before it is committed, and the pull request must say so.

## Continuous integration

`.github/workflows/ci.yml` runs on every pull request and on `main`:

| Check | What it does |
| --- | --- |
| `lint` | XcodeGen drift check, `scripts/lint.sh`, `actionlint` |
| `unit-tests` | `xcodegen generate`, unit and package tests on an iPhone simulator, warnings as errors, and a check that the String Catalog has every text of the app |
| `ui-tests` | `xcodegen generate`, demo-mode UI tests on an iPhone simulator |

CI uses the GitHub-hosted `xcode-27` image with Xcode 27.2 selected explicitly (the newest Xcode on that image). XcodeGen and actionlint are downloaded from their releases and verified by SHA-256; actions are pinned to full commit SHAs.
