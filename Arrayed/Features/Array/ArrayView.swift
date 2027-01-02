import SwiftUI
import UnraidAPI

/// The state of the array, its parity check, and its disks.
struct ArrayView: View {
    let model: QueryModel<ArrayStatusQuery>

    var body: some View {
        QueryContent(model, permission: "ARRAY:READ_ANY") { array in
            List {
                Section {
                    LabeledContent("Status") {
                        HStack(spacing: 6) {
                            StatusDot(color: array.state.color)
                            Text(array.state.title)
                        }
                    }
                    ParityCheckRow(check: array.parityCheck)
                }
                disks(array.parities, title: "Parity")
                disks(array.disks, title: "Array Devices")
                disks(array.caches, title: "Pool Devices")
            }
        }
        .keepsUpdated(model, every: .seconds(30))
        .navigationTitle("Array")
    }

    @ViewBuilder
    private func disks(_ disks: [ArrayStatusQuery.Disk], title: LocalizedStringKey) -> some View {
        // The server also lists slots without a disk.
        let present = disks.filter { $0.status != .notPresent }
        if !present.isEmpty {
            Section(title) {
                ForEach(present) { DiskRow(disk: $0) }
            }
        }
    }
}

/// The progress of the running parity check, or how the last one ended.
struct ParityCheckRow: View {
    let check: ArrayStatusQuery.ParityCheck
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        switch check.status {
        case .running:
            UsageRow(title: "Parity Check", value: progress, color: .controlOrange)
        case .paused:
            UsageRow(title: "Parity Check Paused", value: progress, color: .gray)
        case .completed, .cancelled, .failed, .neverRun, .unknown:
            LabeledContent("Last Parity Check") {
                // Large text moves the value below its title, where it starts on the left.
                VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                    result
                    if check.status != .neverRun, let date = check.startDate {
                        Text(date, format: .dateTime.day().month().year()).font(.caption)
                    }
                }
            }
        }
    }

    private var progress: Double { Double(check.progressPercent ?? 0) / 100 }

    private var result: Text {
        switch check.status {
        case .cancelled: Text("Canceled")
        case .failed: Text("Failed").foregroundStyle(Color.warningText)
        case .neverRun: Text("Never")
        case .completed, .running, .paused, .unknown:
            switch check.errorCount {
            case nil: Text("Unknown")
            case 0: Text("No Errors")
            case .some(let count): Text("\(count) Errors").foregroundStyle(Color.warningText)
            }
        }
    }
}

/// Name, temperature, used space, and problems of one disk.
private struct DiskRow: View {
    let disk: ArrayStatusQuery.Disk

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                StatusDot(color: disk.statusColor)
                ServerTextLabel(disk.name)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Spacer()
                temperature
            }
            if let share = disk.usedShare {
                UsageBar(value: share, color: disk.usageColor)
            }
            space
                .font(.caption)
                .foregroundStyle(.secondary)
            problems
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var temperature: some View {
        if let celsius = disk.temperatureCelsius {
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
        } else if disk.isSpinning == false {
            // Unraid shows the same sign for a sleeping disk.
            Text(verbatim: "*")
                .foregroundStyle(.secondary)
                .accessibilityLabel("Asleep")
        }
    }

    @ViewBuilder private var space: some View {
        if disk.usedShare != nil, let used = disk.fileSystemUsedBytes, let size = disk.fileSystemSizeBytes {
            Text("\(used, format: .byteCount(style: .file)) of \(size, format: .byteCount(style: .file))")
        } else if let size = disk.sizeBytes {
            Text(size, format: .byteCount(style: .file))
        }
    }

    @ViewBuilder private var problems: some View {
        if let problem = disk.problem {
            WarningLabel(problem)
        }
        if let count = disk.errorCount, count > 0 {
            WarningLabel("\(count) Errors")
        }
    }
}

/// A temperature in the unit the user prefers.
struct TemperatureText: View {
    let celsius: Int?

    var body: some View {
        if let celsius {
            Text(
                Measurement(value: Double(celsius), unit: UnitTemperature.celsius),
                format: .measurement(
                    width: .abbreviated,
                    usage: .general,
                    numberFormatStyle: .number.precision(.fractionLength(0))
                )
            )
            .monospacedDigit()
        }
    }
}
