import SwiftUI
import UnraidAPI

/// The overview of the open server.
///
/// Each tile reads only its own data, so a new processor load does not redraw the others.
struct DashboardView: View {
    let session: AppModel.Session
    @Binding var section: AppSection

    private var data: ServerData { session.data }

    var body: some View {
        QueryContent(data.load, permission: "INFO:READ_ANY") { load in
            ScrollView {
                ColumnsLayout {
                    ProcessorTile(system: data.system, load: load.processor)
                    MemoryTile(memory: load.memory)
                    ArrayTile(model: data.array, section: $section)
                    ContainersTile(model: data.containers, section: $section)
                    MachinesTile(model: data.machines, section: $section)
                    ServerTile(system: data.system, versions: data.versions)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .background(Color(.systemGroupedBackground))
            .refreshable { await data.loadOverview() }
        }
        .keepsUpdated(data.load, every: .seconds(5))
        .keepsUpdated(data.system, every: .seconds(300))
        .keepsUpdated(data.array, every: .seconds(30))
        .keepsUpdated(data.containers, every: .seconds(30))
        .keepsUpdated(data.machines, every: .seconds(30))
        .keepsUpdated(data.versions, every: .seconds(3600))
        .onChange(of: data.load.error == nil) { _, isAnswering in
            // The server may have been restarted meanwhile.
            if isAnswering { Task { await data.system.load() } }
        }
        .navigationTitle(title)
    }

    private var title: Text {
        if let name = session.name ?? data.system.value?.serverName?.value {
            Text(verbatim: name)
        } else {
            Text("Demo Server")
        }
    }
}

private struct ProcessorTile: View {
    let system: QueryModel<SystemQuery>
    let load: SystemLoadQuery.ProcessorLoad?

    var body: some View {
        Tile("Processor", icon: "cpu", detail: system.value?.processor.brand.map { Text(verbatim: $0.value) }) {
            if let load {
                let share = load.percent / 100
                UsageRow(title: "Overall Load", value: share, color: .usage(share))
                ThreadBars(percents: load.threadPercents)
            } else {
                Text("The server did not report its load.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One small bar per thread. VoiceOver skips them, because the overall load says enough.
private struct ThreadBars: View {
    let percents: [Double]
    @State private var showsAll = false

    private static let shortCount = 16
    private static let columns = [GridItem(.flexible(), spacing: 16), GridItem(.flexible())]

    var body: some View {
        let count = showsAll ? percents.count : min(percents.count, Self.shortCount)
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Self.columns, spacing: 7) {
                // The number of a thread is its identity.
                ForEach(0..<count, id: \.self) { thread in
                    let share = percents[thread] / 100
                    HStack(spacing: 8) {
                        Text(verbatim: "\(thread)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 16, alignment: .trailing)
                        UsageBar(value: share, color: .usage(share))
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            if percents.count > Self.shortCount {
                Button(showsAll ? "Show Fewer Threads" : "Show All \(percents.count) Threads") {
                    showsAll.toggle()
                }
                .font(.subheadline)
                .multilineTextAlignment(.leading)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct MemoryTile: View {
    let memory: SystemLoadQuery.Memory?

    var body: some View {
        if let memory {
            let share = memory.usedPercent / 100
            Tile("Memory", icon: "memorychip", detail: Text(memory.totalBytes, format: .byteCount(style: .memory))) {
                UsageRow(title: "In Use", value: share, color: .usage(share))
            }
        }
    }
}

private struct ArrayTile: View {
    let model: QueryModel<ArrayStatusQuery>
    @Binding var section: AppSection

    var body: some View {
        SectionTile("Array", icon: "internaldrive", model: model, opens: .array, section: $section) { array in
            Text(array.state.title)
        } content: { array in
            if let share = array.usedShare {
                UsageRow(title: "Used Space", value: share, color: .usage(share))
            }
            if [.running, .paused].contains(array.parityCheck.status) {
                ParityCheckRow(check: array.parityCheck)
            }
            ProblemList((array.parities + array.disks + array.caches).filter(\.needsAttention)) { disk in
                ProblemRow(name: disk.name, isSevere: disk.isInTrouble) {
                    if let problem = disk.problem {
                        Text(problem)
                    } else if let count = disk.errorCount, count > 0 {
                        Text("\(count) Errors")
                    } else {
                        TemperatureText(celsius: disk.temperatureCelsius)
                    }
                }
            }
        }
    }
}

/// The first things that need attention, and how many more there are.
private struct ProblemList<Item: Identifiable, Row: View>: View {
    private let items: [Item]
    private let row: (Item) -> Row

    private static var maxCount: Int { 3 }

    init(_ items: [Item], @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.row = row
    }

    var body: some View {
        ForEach(items.prefix(Self.maxCount), content: row)
        if items.count > Self.maxCount {
            Text("And \(items.count - Self.maxCount) more")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

/// One line about something that needs attention: its name and what is wrong.
private struct ProblemRow<Detail: View>: View {
    let name: ServerText?
    let isSevere: Bool
    @ViewBuilder let detail: Detail

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(isSevere ? .red : .orange)
                .accessibilityHidden(true)
            ServerTextLabel(name)
                .lineLimit(1)
            Spacer()
            detail
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

private struct ContainersTile: View {
    let model: QueryModel<ContainersQuery>
    @Binding var section: AppSection

    var body: some View {
        SectionTile("Docker", icon: "shippingbox", model: model, opens: .docker, section: $section) { answer in
            StartedCount.text(answer.containers.count { $0.state == .running }, of: answer.containers.count)
        } content: { answer in
            ProblemList(answer.containers.filter(\.isUnhealthy)) { container in
                ProblemRow(name: container.name, isSevere: false) { Text(container.runState.title) }
            }
        }
    }
}

private struct MachinesTile: View {
    let model: QueryModel<VirtualMachinesQuery>
    @Binding var section: AppSection

    var body: some View {
        SectionTile("VMs", icon: "desktopcomputer", model: model, opens: .virtualMachines, section: $section) {
            answer in
            StartedCount.text(answer.machines.count { $0.state.runState == .started }, of: answer.machines.count)
        } content: { answer in
            ProblemList(answer.machines.filter { $0.state == .crashed }) { machine in
                ProblemRow(name: machine.name, isSevere: true) { Text(machine.state.runState.title) }
            }
        }
    }
}

private enum StartedCount {
    static func text(_ started: Int, of total: Int) -> Text {
        total == 0 ? Text("None") : Text("\(started) of \(total) started")
    }
}

/// A tile that summarizes a section and opens it. It disappears if the API key may not read the section.
private struct SectionTile<Query: QueryOperation, Content: View>: View where Query.Response: Equatable {
    private let title: LocalizedStringKey
    private let icon: String
    private let model: QueryModel<Query>
    private let destination: AppSection
    @Binding private var section: AppSection
    private let detail: (Query.Response) -> Text
    private let content: (Query.Response) -> Content

    init(
        _ title: LocalizedStringKey,
        icon: String,
        model: QueryModel<Query>,
        opens destination: AppSection,
        section: Binding<AppSection>,
        detail: @escaping (Query.Response) -> Text,
        @ViewBuilder content: @escaping (Query.Response) -> Content
    ) {
        self.title = title
        self.icon = icon
        self.model = model
        self.destination = destination
        _section = section
        self.detail = detail
        self.content = content
    }

    var body: some View {
        if model.blockingError != .permissionDenied {
            Button {
                section = destination
            } label: {
                if model.blockingError == nil, let value = model.value {
                    Tile(title, icon: icon, detail: detail(value)) { content(value) }
                } else {
                    Tile(title, icon: icon, detail: model.blockingError.map { _ in Text("Not Available") })
                }
            }
            .buttonStyle(.plain)
        }
    }
}

private struct ServerTile: View {
    let system: QueryModel<SystemQuery>
    let versions: QueryModel<ServerVersionsQuery>

    var body: some View {
        Tile("Server", icon: "server.rack") {
            VStack(spacing: 8) {
                if let bootDate = system.value?.bootDate {
                    TimelineView(.everyMinute) { context in
                        if let uptime = Uptime.text(from: bootDate, to: context.date) {
                            LabeledContent("Uptime", value: uptime)
                                .accessibilityElement(children: .combine)
                        }
                    }
                }
                if let versions = versions.value {
                    LabeledContent("Unraid") { ServerTextLabel(versions.unraid) }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("dashboard.unraidVersion")
                    LabeledContent("API") { ServerTextLabel(versions.api) }
                        .accessibilityElement(children: .combine)
                }
            }
            .font(.subheadline)
        }
    }
}

enum Uptime {
    /// Days and hours since the server started, or hours and minutes on the first day.
    /// `nil` if the clock of the server is ahead of this device.
    static func text(from bootDate: Date, to now: Date) -> String? {
        guard bootDate < now else { return nil }
        let fields: Set<Date.ComponentsFormatStyle.Field> =
            now.timeIntervalSince(bootDate) < 86_400 ? [.hour, .minute] : [.day, .hour]
        return (bootDate..<now).formatted(.components(style: .wide, fields: fields))
    }
}
