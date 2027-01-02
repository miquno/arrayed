import UnraidAPI

/// What the app knows about the open server. All sections share it, so they agree and do not ask twice.
///
/// It lives only in memory and goes away when another server is opened.
@MainActor
final class ServerData {
    let versions: QueryModel<ServerVersionsQuery>
    let system: QueryModel<DashboardQuery>
    let array: QueryModel<ArrayStatusQuery>
    let containers: QueryModel<ContainersQuery>
    let machines: QueryModel<VirtualMachinesQuery>

    init(client: UnraidClient) {
        versions = QueryModel(client: client, query: ServerVersionsQuery())
        system = QueryModel(client: client, query: DashboardQuery())
        array = QueryModel(client: client, query: ArrayStatusQuery())
        containers = QueryModel(client: client, query: ContainersQuery())
        machines = QueryModel(client: client, query: VirtualMachinesQuery())
    }

    /// Loads everything the dashboard shows, at the same time.
    func loadOverview() async {
        async let system: Void = system.load()
        async let array: Void = array.load()
        async let containers: Void = containers.load()
        async let machines: Void = machines.load()
        _ = await (system, array, containers, machines)
    }
}
