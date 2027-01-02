# Scripts

| Script | Purpose |
| --- | --- |
| `render-views.sh` | Renders the app's views and design mocks to PNG. |
| `app-store-screenshots.sh` | Takes the screenshots for the App Store in demo mode, in English and German. |
| `lint.sh` | Runs `swift-format lint --strict`, `check-sources.sh`, and `check-translations.py`. |
| `format.sh` | Formats all Swift sources in place. |
| `check-sources.sh` | Enforces project rules: no `print`, logging only via `ArrayedLog`, `URLSession` only in the transport, no networking in the demo server, no web views, no global ATS exceptions, no required-reason APIs without an entry in the privacy manifest, `confirm()` only in the confirmation flow. |
| `check-translations.py` | Checks that every text has a translation. With the DerivedData folder of a build, also that the String Catalog has exactly the texts of the app; `--update` corrects it. |
| `find-simulator.sh` | Prints the UDID of the first available iPhone or iPad simulator. |
| `ci/select-xcode.sh` | CI only: selects an exact Xcode version. |
| `ci/install-tools.sh` | CI only: installs pinned XcodeGen and actionlint, verified by SHA-256. |

## render-views.sh

```bash
scripts/render-views.sh [--device iphone|ipad|both] [--only Name,Name] [--sizes large,accessibility3] [--language en|de] [--mocks-only]
```

- Builds once for the simulator, then runs `ArrayedTests/ViewRenderTests` on an iPhone and an iPad simulator (default: both).
- Renders each view in light and dark mode at every requested Dynamic Type size (default: `large`). Sizes: `xSmall`, `small`, `medium`, `large`, `xLarge`, `xxLarge`, `xxxLarge`, `accessibility1` … `accessibility5`.
- `--only` limits rendering to the named views (`Home`, `Demo`, or a mock's `renderName`). `--mocks-only` skips the app's own views.
- `--language` renders the app in German instead of English.
- Output: `scratch/renders/<timestamp>-<language>/<iphone|ipad>/<View>-<light|dark>-<size>.png`, plus build and test logs.
- Simulators: the first available ones, or the UDIDs in `ARRAYED_IPHONE_SIMULATOR` and `ARRAYED_IPAD_SIMULATOR`.
- Views render inside a real window of the test host, so lists and navigation bars look as on a device. All data comes from the demo server.

Design mocks live in `scratch/mocks/`; see [docs/design-process.md](../docs/design-process.md).
