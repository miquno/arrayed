import SwiftUI
import UnraidAPI

/// The running parity check and the earlier ones.
struct ParityChecksView: View {
    let data: ServerData

    var body: some View {
        List {
            if let check = data.array.value?.parityCheck, check.isActive {
                Section(check.status == .paused ? "Paused" : "Running") {
                    UsageRow(title: "Progress", value: check.progress, color: .controlOrange)
                    if let speed = check.megabytesPerSecond {
                        LabeledContent("Speed") { SpeedText(bytesPerSecond: Int64(speed) * 1_000_000) }
                    }
                    if let date = check.startDate {
                        LabeledContent("Started on") {
                            Text(date, format: .dateTime.day().month().hour().minute())
                        }
                    }
                }
            }
            Section("Earlier Checks") {
                history
            }
        }
        .refreshable {
            async let array: Void = data.array.load()
            async let history: Void = data.parityHistory.load()
            _ = await (array, history)
        }
        .keepsUpdated(data.array, every: .seconds(15))
        .keepsUpdated(data.parityHistory, every: .seconds(600))
        .navigationTitle("Parity Checks")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var history: some View {
        if let checks = data.parityHistory.value?.checks, !checks.isEmpty {
            ForEach(checks, id: \.endDate) { ParityHistoryRow(check: $0) }
        } else if data.parityHistory.value != nil || data.parityHistory.error == .graphQL {
            // The server answers with an error until it has finished its first check.
            Text("None Yet").foregroundStyle(.secondary)
        } else if let error = data.parityHistory.error {
            VStack(alignment: .leading, spacing: 6) {
                Text(error.title)
                Button("Try Again", action: data.parityHistory.retry)
            }
        } else {
            ProgressView().frame(maxWidth: .infinity)
        }
    }
}

private struct ParityHistoryRow: View {
    let check: ParityHistoryQuery.Check

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    date
                    Spacer()
                    result
                }
                VStack(alignment: .leading, spacing: 3) {
                    date
                    result
                }
            }
            HStack(spacing: 12) {
                if let seconds = check.durationSeconds {
                    Text(
                        Duration.seconds(seconds),
                        format: .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 2)
                    )
                }
                if let speed = check.bytesPerSecond {
                    SpeedText(bytesPerSecond: speed)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var date: some View {
        if let date = check.endDate {
            Text(date, format: .dateTime.day().month().year()).fontWeight(.medium)
        }
    }

    private var result: some View {
        Text(ParityResult.title(check.status, errorCount: check.errorCount))
            .foregroundStyle(
                ParityResult.hasProblem(check.status, errorCount: check.errorCount) ? Color.warningText : .secondary)
    }
}

private struct SpeedText: View {
    let bytesPerSecond: Int64

    var body: some View {
        Text("\(bytesPerSecond, format: .byteCount(style: .file))/s")
    }
}
