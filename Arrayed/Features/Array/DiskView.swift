import SwiftUI
import UnraidAPI

/// One disk of the array or a pool. Its serial number is not shown, because it identifies the disk.
struct DiskView: View {
    let id: ServerText
    let model: QueryModel<ArrayStatusQuery>

    private var disk: ArrayStatusQuery.Disk? {
        guard let array = model.value else { return nil }
        return [array.parities, array.disks, array.caches].joined().first { $0.id == id }
    }

    var body: some View {
        Group {
            if let disk {
                page(for: disk)
            } else {
                EmptySectionView(title: "This disk is no longer in the server.", icon: "internaldrive")
            }
        }
        .keepsUpdated(model, every: .seconds(30))
        .navigationTitle(disk?.name.map { Text(verbatim: $0.value) } ?? Text("Disk"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func page(for disk: ArrayStatusQuery.Disk) -> some View {
        List {
            Section {
                LabeledContent("Status") {
                    HStack(spacing: 6) {
                        StatusDot(color: disk.statusColor)
                        Text(disk.problem ?? (disk.isSpinning == false ? "Asleep" : "Healthy"))
                            .foregroundStyle(disk.problem == nil ? Color.secondary : .warningText)
                    }
                }
                if let celsius = disk.temperatureCelsius {
                    LabeledContent("Temperature") {
                        HStack(spacing: 6) {
                            if let color = disk.temperatureLevel.color {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.footnote)
                                    .foregroundStyle(color)
                                    .accessibilityLabel("Hot")
                            }
                            TemperatureText(celsius: celsius)
                                .foregroundStyle(disk.temperatureLevel.textColor)
                        }
                    }
                }
                if let count = disk.errorCount {
                    LabeledContent("Errors") {
                        Text(count, format: .number)
                            .foregroundStyle(count > 0 ? Color.warningText : .secondary)
                    }
                }
            }
            if let share = disk.usedShare, let used = disk.fileSystemUsedBytes, let size = disk.fileSystemSizeBytes {
                Section("Space") {
                    UsageRow(title: "Used Space", value: share, color: disk.usageColor)
                    bytes(used, title: "Used")
                    bytes(max(0, size - used), title: "Free")
                }
            }
            Section("Device") {
                if let device = disk.device {
                    DetailRow("Device", text: device)
                }
                if let isRotational = disk.isRotational {
                    LabeledContent("Type") { Text(isRotational ? "Hard Disk" : "SSD") }
                }
                if let fileSystem = disk.fileSystem, !fileSystem.value.isEmpty {
                    LabeledContent("File System") { Text(verbatim: fileSystem.value.uppercased()) }
                }
                if let size = disk.sizeBytes {
                    bytes(size, title: "Size")
                }
            }
        }
        .refreshable { await model.load() }
    }

    private func bytes(_ count: Int64, title: LocalizedStringKey) -> some View {
        LabeledContent(title) { Text(count, format: .byteCount(style: .file)) }
    }
}
