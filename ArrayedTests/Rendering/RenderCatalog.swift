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
            RenderEntry(name: "Home") { AnyView(HomeView()) },
            RenderEntry(name: "Demo") {
                let model = DemoModel()
                await model.load()
                return AnyView(NavigationStack { DemoView(model: model) })
            },
        ]
    }

    @MainActor static var mocks: [RenderEntry] {
        let provider = NSClassFromString("ArrayedTests.ScratchMockCatalog") as? RenderMockProviding.Type
        return provider?.entries ?? []
    }
}
