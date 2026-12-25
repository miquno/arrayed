import SwiftUI

@testable import Arrayed

/// One view that `scripts/render-views.sh` renders to PNG.
struct RenderEntry {
    let name: String
    let make: @MainActor () async -> AnyView
}

/// A throwaway design mock in `scratch/mocks/`. The render script finds every type that conforms and
/// renders it next to the app's own views. Mocks are never committed.
protocol RenderMock: View {
    init()
    static var renderName: String { get }
}

/// Implemented by the catalog the render script writes into `scratch/mocks/` when mocks exist.
protocol RenderMockProviding: AnyObject {
    @MainActor static var entries: [RenderEntry] { get }
}

enum RenderCatalog {
    /// The app's views, always with demo data.
    @MainActor static var builtIn: [RenderEntry] {
        [
            RenderEntry(name: "Welcome") { AnyView(WelcomeView(openDemo: {})) },
            RenderEntry(name: "Dashboard") { await shell(.dashboard) },
            RenderEntry(name: "Docker") { await shell(.docker) },
            RenderEntry(name: "Servers") {
                let model = AppModel()
                model.openDemo()
                return AnyView(ServersView(model: model))
            },
        ]
    }

    @MainActor private static func shell(_ section: AppSection) async -> AnyView {
        let model = AppModel()
        model.openDemo()
        return AnyView(RootView(model: model, section: section))
    }

    @MainActor static var mocks: [RenderEntry] {
        let provider = NSClassFromString("ArrayedTests.ScratchMockCatalog") as? RenderMockProviding.Type
        return provider?.entries ?? []
    }
}
