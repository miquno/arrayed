import Foundation
import SwiftUI
import Testing
import UIKit

/// Renders views to PNG for design reviews and pull request screenshots.
///
/// Runs only when `scripts/render-views.sh` sets `ARRAYED_RENDER_DIR`; a normal test run skips it.
/// Views render inside a real window of the test host, so lists and navigation bars look as on device.
@MainActor
@Suite("View rendering", .enabled(if: ProcessInfo.processInfo.environment["ARRAYED_RENDER_DIR"] != nil))
struct ViewRenderTests {
    private let environment = ProcessInfo.processInfo.environment

    @Test("Render the selected views in light and dark mode")
    func renderViews() async throws {
        let directory = URL(fileURLWithPath: try #require(environment["ARRAYED_RENDER_DIR"]), isDirectory: true)
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
        let output = directory.appendingPathComponent(device, isDirectory: true)
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let sizes = (environment["ARRAYED_RENDER_SIZES"] ?? "large").split(separator: ",").map(String.init)
        let only = Set((environment["ARRAYED_RENDER_ONLY"] ?? "").split(separator: ",").map(String.init))
        let includeBuiltIn = environment["ARRAYED_RENDER_MOCKS_ONLY"] != "1"

        let entries = (includeBuiltIn ? RenderCatalog.builtIn : []) + RenderCatalog.mocks
        let selected = entries.filter { only.isEmpty || only.contains($0.name) }
        #expect(!selected.isEmpty, "no views matched the selection")

        for entry in selected {
            for style in [UIUserInterfaceStyle.light, .dark] {
                for size in sizes {
                    let category = try #require(Self.contentSizeCategory(size), "unknown Dynamic Type size")
                    let view = await entry.make()
                    let png = try await render(view, in: scene, style: style, category: category)
                    let name = "\(entry.name)-\(style == .dark ? "dark" : "light")-\(size).png"
                    try png.write(to: output.appendingPathComponent(name))
                }
            }
        }
    }

    private func render(
        _ view: AnyView,
        in scene: UIWindowScene,
        style: UIUserInterfaceStyle,
        category: UIContentSizeCategory
    ) async throws -> Data {
        let window = UIWindow(windowScene: scene)
        window.frame = scene.screen.bounds
        window.overrideUserInterfaceStyle = style
        window.traitOverrides.preferredContentSizeCategory = category
        window.rootViewController = UIHostingController(rootView: view)
        window.isHidden = false
        defer { window.isHidden = true }

        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(400))
        window.layoutIfNeeded()

        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        return renderer.pngData { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
    }

    private static func contentSizeCategory(_ name: String) -> UIContentSizeCategory? {
        let categories: [String: UIContentSizeCategory] = [
            "xSmall": .extraSmall, "small": .small, "medium": .medium, "large": .large,
            "xLarge": .extraLarge, "xxLarge": .extraExtraLarge, "xxxLarge": .extraExtraExtraLarge,
            "accessibility1": .accessibilityMedium, "accessibility2": .accessibilityLarge,
            "accessibility3": .accessibilityExtraLarge, "accessibility4": .accessibilityExtraExtraLarge,
            "accessibility5": .accessibilityExtraExtraExtraLarge,
        ]
        return categories[name]
    }
}
