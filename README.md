# Arrayed

Arrayed ("Arrayed: Client for Unraid") is an independent, open-source app for iPhone and iPad that monitors and manages Unraid® servers through the official Unraid API.

Unraid® is a registered trademark of Lime Technology, Inc. This application is not affiliated with, endorsed, or sponsored by Lime Technology, Inc.

## Status

Arrayed is in early development and not available on the App Store yet. You can add one or more servers, see their dashboard, array, Docker containers, and VMs, and try the offline demo server. The app is available in English and German. You can start, restart, and stop containers and VMs, and read and archive notifications. Features arrive step by step through the [roadmap issues](https://github.com/miquno/arrayed/issues).

## Principles

- **Talks only to your server.** Arrayed connects to the servers you configure and nothing else: no telemetry, analytics, ads, tracking, or third-party services.
- **Keys stay on your device.** API keys are stored in the Keychain, available only on this device while it is unlocked. An optional app lock also asks for Face ID, Touch ID, or the passcode.
- **Least privilege.** Arrayed uses only the official Unraid API and documents the minimum API key permissions per feature. A read-only key is enough for monitoring.
- **No change without your confirmation.** Anything that changes your server (starting or stopping containers, VMs, or the array) runs only after you explicitly confirm it, and is never retried automatically.
- **Server data is untrusted.** Names, logs, and messages from the server are size-limited and always shown as plain text.

Details: [docs/security-model.md](docs/security-model.md) and the [privacy policy](docs/privacy-policy.md).

## Requirements

- Unraid 7.2 or later (the API is built into the operating system; no plugin needed). See [docs/unraid-api.md](docs/unraid-api.md).
- iOS or iPadOS 18.0 or later.
- To build: Xcode 27.2 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.46.0 or later.

## Build and test

```bash
xcodegen generate
xcodebuild test -project Arrayed.xcodeproj -scheme Arrayed -destination "id=$(scripts/find-simulator.sh iPhone)"
```

More commands (unit tests only, UI tests in demo mode, rendering views, linting): [docs/development.md](docs/development.md).

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first and open an issue before starting larger work.

## Security

Please do not report vulnerabilities in public issues. Use [private vulnerability reporting](https://github.com/miquno/arrayed/security/advisories/new) instead. See [SECURITY.md](SECURITY.md).

## License

Arrayed is licensed under the [Mozilla Public License 2.0](LICENSE). The license does not grant rights to the name "Arrayed" or its icon.
