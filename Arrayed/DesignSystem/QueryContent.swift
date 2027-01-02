import SwiftUI
import UnraidAPI

/// Shows the answer to a query, or that it is loading, or why it is missing.
struct QueryContent<Query: QueryOperation, Content: View>: View where Query.Response: Equatable {
    private let model: QueryModel<Query>
    private let permission: String
    private let serverErrorAdvice: LocalizedStringKey?
    private let content: (Query.Response) -> Content

    /// - Parameters:
    ///   - permission: The permission the API key needs, such as `ARRAY:READ_ANY`.
    ///   - serverErrorAdvice: What it usually means here if the server reports an error of its own.
    init(
        _ model: QueryModel<Query>,
        permission: String,
        serverErrorAdvice: LocalizedStringKey? = nil,
        @ViewBuilder content: @escaping (Query.Response) -> Content
    ) {
        self.model = model
        self.permission = permission
        self.serverErrorAdvice = serverErrorAdvice
        self.content = content
    }

    var body: some View {
        if let error = model.blockingError {
            FailureView(
                error: error,
                permission: permission,
                serverErrorAdvice: serverErrorAdvice,
                retry: model.retry
            )
        } else if let value = model.value {
            content(value)
                .refreshable { await model.load() }
                .safeAreaInset(edge: .bottom) {
                    if let error = model.error {
                        OutdatedNotice(error: error)
                    }
                }
        } else {
            LoadingView()
        }
    }
}

/// Appears only after a moment, because most answers arrive before anyone could read it.
private struct LoadingView: View {
    @State private var isVisible = false

    var body: some View {
        ProgressView("Loading…")
            .opacity(isVisible ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .task {
                try? await Task.sleep(for: .milliseconds(400))
                isVisible = true
            }
    }
}

/// Fills a section that has nothing to list.
struct EmptySectionView: View {
    let title: LocalizedStringKey
    let icon: String

    var body: some View {
        ContentUnavailableView(title, systemImage: icon)
            .background(Color(.systemGroupedBackground))
    }
}

/// Fills a section whose data could not be read.
struct FailureView: View {
    let error: UnraidAPIError
    let permission: String
    var serverErrorAdvice: LocalizedStringKey?
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(error.title, systemImage: error == .permissionDenied ? "lock" : "exclamationmark.triangle")
        } description: {
            Text(error == .graphQL ? serverErrorAdvice ?? error.advice : error.advice)
            if error == .permissionDenied {
                Text("It needs the role VIEWER or this permission:")
                Text(verbatim: permission).monospaced()
            }
        } actions: {
            Button("Try Again", action: retry)
        }
        .background(Color(.systemGroupedBackground))
    }
}

/// Tells that the content on screen is older than it should be.
struct OutdatedNotice: View {
    let error: UnraidAPIError

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Not Up to Date").fontWeight(.semibold)
                Text(error.title).foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }
}
