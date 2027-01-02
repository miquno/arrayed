import UnraidAPI

/// What the app knows about the open server. All sections share it, so they agree and do not ask twice.
///
/// It lives only in memory and goes away when another server is opened.
@MainActor
final class ServerData {
    let versions: QueryModel<ServerVersionsQuery>
    let system: QueryModel<SystemQuery>
    let load: QueryModel<SystemLoadQuery>
    let array: QueryModel<ArrayStatusQuery>
    let parityHistory: QueryModel<ParityHistoryQuery>
    let containers: QueryModel<ContainersQuery>
    let machines: QueryModel<VirtualMachinesQuery>
    let unreadCount: QueryModel<UnreadCountQuery>
    let unreadNotifications: QueryModel<NotificationsQuery>
    let archivedNotifications: QueryModel<NotificationsQuery>
    /// What the API key may change.
    let keyRights: QueryModel<KeyRightsQuery>
    // The actions live here, so that they end properly even if the user leaves the page.
    let containerActions: ActionRunner
    let machineActions: ActionRunner
    let notificationActions: ActionRunner
    private let client: UnraidClient

    init(client: UnraidClient) {
        self.client = client
        versions = QueryModel(client: client, query: ServerVersionsQuery())
        system = QueryModel(client: client, query: SystemQuery())
        load = QueryModel(client: client, query: SystemLoadQuery())
        array = QueryModel(client: client, query: ArrayStatusQuery())
        parityHistory = QueryModel(client: client, query: ParityHistoryQuery())
        containers = QueryModel(client: client, query: ContainersQuery())
        machines = QueryModel(client: client, query: VirtualMachinesQuery())
        unreadCount = QueryModel(client: client, query: UnreadCountQuery())
        unreadNotifications = QueryModel(client: client, query: NotificationsQuery(folder: .unread))
        archivedNotifications = QueryModel(client: client, query: NotificationsQuery(folder: .archive))
        keyRights = QueryModel(client: client, query: KeyRightsQuery())
        containerActions = ActionRunner(client: client)
        machineActions = ActionRunner(client: client)
        notificationActions = ActionRunner(client: client)
    }

    /// Only the page of the container needs it, so it is not kept here.
    func webInterface(of container: ServerText) -> QueryModel<ContainerWebInterfaceQuery> {
        QueryModel(client: client, query: ContainerWebInterfaceQuery(id: container))
    }

    /// Whether the API key is known to lack the right to change `resource`.
    func isReadOnly(for resource: KeyRightsQuery.Resource) -> Bool {
        keyRights.value?.allowsChanges(to: resource) == false
    }

    /// Loads both folders again after a notification was moved.
    func loadNotifications() async {
        async let count: Void = unreadCount.load()
        async let unread: Void = unreadNotifications.load()
        async let archive: Void = archivedNotifications.load()
        _ = await (count, unread, archive)
    }

    /// Loads everything the dashboard shows, at the same time.
    func loadOverview() async {
        async let system: Void = system.load()
        async let load: Void = load.load()
        async let array: Void = array.load()
        async let containers: Void = containers.load()
        async let machines: Void = machines.load()
        _ = await (system, load, array, containers, machines)
    }
}
