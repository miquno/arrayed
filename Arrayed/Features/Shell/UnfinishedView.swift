import SwiftUI

/// Stands in for a part of the app that is not built yet.
struct UnfinishedView: View {
    let icon: String

    var body: some View {
        ContentUnavailableView(
            "Not Available Yet",
            systemImage: icon,
            description: Text("This part of Arrayed is still in development.")
        )
    }
}

struct UnfinishedSheet: View {
    let title: LocalizedStringKey
    let icon: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            UnfinishedView(icon: icon)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}
