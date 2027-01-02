import UnraidAPI

/// What the app knows about the open server. All sections share it, so they agree and do not ask twice.
///
/// It lives only in memory and goes away when another server is opened.
@MainActor
final class ServerData {
    let array: QueryModel<ArrayStatusQuery>

    init(client: UnraidClient) {
        array = QueryModel(client: client, query: ArrayStatusQuery())
    }
}
