import SwiftUI

/// The placeholder start screen. Real navigation arrives through the design process.
struct HomeView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        DemoView()
                    } label: {
                        Label("Demo Server", systemImage: "server.rack")
                    }
                    .accessibilityIdentifier("home.demo")
                } footer: {
                    Text("Explore Arrayed with synthetic data. Demo mode never connects to a network.")
                }

                Section {
                } footer: {
                    Text("Unraid® is a trademark of Lime Technology, Inc. Not affiliated.")
                }
            }
            .navigationTitle("Arrayed")
        }
    }
}

#Preview {
    HomeView()
}
