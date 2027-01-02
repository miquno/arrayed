import SwiftUI

/// A box of the dashboard: icon, title, a short detail, and optional content.
struct Tile<Content: View>: View {
    private let title: LocalizedStringKey
    private let icon: String
    private let detail: Text?
    private let content: Content
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: LocalizedStringKey, icon: String, detail: Text? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.detail = detail
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 10))
    }

    /// Title and detail share a line, unless the text is so large that neither would fit.
    private var header: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(.tint)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            // The detail takes what the title leaves, instead of half of the line.
            .layoutPriority(1)
            detail
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(isStacked ? .leading : .trailing)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: isStacked ? .leading : .trailing)
        }
    }
}

extension Tile where Content == EmptyView {
    init(_ title: LocalizedStringKey, icon: String, detail: Text? = nil) {
        self.init(title, icon: icon, detail: detail) { EmptyView() }
    }
}
