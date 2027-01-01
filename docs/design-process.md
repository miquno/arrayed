# Design Process

UI work happens in two steps: a design proposal with alternatives, then the implementation of the chosen variant.

## 1. Proposal

1. Open a design issue with the *Design proposal* form.
2. Build several alternative mockups (usually three to five) as SwiftUI views in `scratch/mocks/`. This folder is ignored by git; mocks are throwaway code and are never committed.
3. Render them with `scripts/render-views.sh --mocks-only` in light and dark mode, on iPhone and iPad, and at a large Dynamic Type size.
4. Post the renders in the issue with the trade-offs of each variant. The maintainer picks one.

## 2. Implementation

Implement the chosen variant in a pull request that references the design issue, with screenshots from the demo server for every changed screen.

## Writing a mock

A mock is a `View` that conforms to `RenderMock` and has a parameterless initializer:

```swift
import SwiftUI

struct ContainerListVariantA: RenderMock {
    static let renderName = "ContainerList-A"

    var body: some View {
        List {
            Text(verbatim: "media-server")
        }
    }
}
```

`scripts/render-views.sh` finds every `struct <Name>: RenderMock` in `scratch/mocks/*.swift`, registers it, and renders it next to the app's own views. Mocks may use the app's internal types and demo data.

## Checklist

- System components and standard spacing first; follow the Human Interface Guidelines.
- Works in light and dark mode, on iPhone and iPad, in portrait and landscape.
- Dynamic Type up to the accessibility sizes without truncating essential information.
- VoiceOver: meaningful labels, logical order, grouped rows where appropriate.
- Contrast meets WCAG AA; color is never the only signal.
- Loading, empty, error, and missing-permission states are designed, not left to chance.
- Disruptive and destructive actions show a confirmation with a clear consequence.
- Server text is shown verbatim and survives very long, empty, and unusual values.

## Screenshots

- Demo data only: never a real server, real names, or real addresses.
- Render with `scripts/render-views.sh`; include iPhone light and dark, iPad where the layout differs, and German (`--language de`).
- No Unraid logos or other third-party trademarks as graphics.
