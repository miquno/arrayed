import SwiftUI
import UnraidAPI

extension ArrayStatusQuery.Disk {
    enum TemperatureLevel {
        case normal
        case warm
        case hot

        var color: Color? {
            switch self {
            case .normal: nil
            case .warm: .orange
            case .hot: .red
            }
        }

        /// Darker than the color of the symbol, so that the number is easy to read.
        var textColor: Color {
            switch self {
            case .normal: .secondary
            case .warm: .accentColor
            case .hot: .warningText
            }
        }
    }

    /// Compared with Unraid's default limits, because the API does not report the ones set on the server.
    /// Flash memory tolerates more heat than a hard disk.
    var temperatureLevel: TemperatureLevel {
        guard let temperatureCelsius else { return .normal }
        let (warm, hot) = isRotational == false ? (60, 70) : (45, 55)
        return if temperatureCelsius >= hot { .hot } else if temperatureCelsius >= warm { .warm } else { .normal }
    }

    /// The used share of the file system, 0 through 1. `nil` for disks without one, such as parity disks.
    var usedShare: Double? {
        guard let used = fileSystemUsedBytes, let size = fileSystemSizeBytes, size > 0 else { return nil }
        return min(1, Double(used) / Double(size))
    }

    /// Follows the limits set on the server for this disk, or Unraid's defaults. A limit of 0 turns the warning off.
    var usageColor: Color {
        let percent = (usedShare ?? 0) * 100
        let critical = criticalUsagePercent ?? 90
        let warning = warningUsagePercent ?? 70
        if critical > 0, percent >= Double(critical) { return .red }
        return warning > 0 && percent >= Double(warning) ? .orange : .green
    }

    /// Whether the disk does not work or has errors. A hot disk is only a warning until it reaches the upper limit.
    var isInTrouble: Bool {
        problem != nil || (errorCount ?? 0) > 0 || temperatureLevel == .hot
    }

    /// Whether the user should look at the disk. Slots without a disk never need attention.
    var needsAttention: Bool {
        status != .notPresent && (isInTrouble || temperatureLevel == .warm)
    }

    /// What is wrong with the disk, or `nil` if it works.
    var problem: LocalizedStringKey? {
        switch status {
        case .healthy, .notPresent: nil
        case .missing: "Missing"
        case .invalid: "Content Not Valid"
        case .wrong: "Wrong Disk"
        case .disabled, .disabledNotPresent, .disabledNew: "Disabled"
        case .new: "New Disk"
        case .unknown, nil: "Unknown Status"
        }
    }

    var statusColor: Color {
        switch status {
        case .healthy, .notPresent: isSpinning == false ? .gray : .green
        case .new, .unknown, nil: .orange
        case .missing, .invalid, .wrong, .disabled, .disabledNotPresent, .disabledNew: .red
        }
    }
}

extension ArrayStatusQuery.Response {
    /// The used share of all data disks, 0 through 1. `nil` if there are none.
    var usedShare: Double? {
        guard let usedBytes, let totalBytes, totalBytes > 0 else { return nil }
        return min(1, Double(usedBytes) / Double(totalBytes))
    }
}

/// How a parity check ended.
enum ParityResult {
    /// Without an error count, the app does not claim that there were no errors.
    static func title(_ status: ArrayStatusQuery.ParityCheck.Status, errorCount: Int?) -> LocalizedStringKey {
        switch status {
        case .completed:
            switch errorCount {
            case nil: "Completed"
            case 0: "No Errors"
            case .some(let count): "\(count) Errors"
            }
        case .cancelled: "Canceled"
        case .failed: "Failed"
        case .neverRun: "Never"
        case .running, .paused, .unknown: "Unknown"
        }
    }

    static func hasProblem(_ status: ArrayStatusQuery.ParityCheck.Status, errorCount: Int?) -> Bool {
        status == .failed || status == .completed && (errorCount ?? 0) > 0
    }
}

extension ArrayStatusQuery.ParityCheck {
    var isActive: Bool { status == .running || status == .paused }

    /// 0 through 1.
    var progress: Double { Double(progressPercent ?? 0) / 100 }

    /// The number of errors of the last check. Servers up to now report it only in the history, whose first entry is
    /// the last check.
    func errorCount(from history: ParityHistoryQuery.Response?) -> Int? {
        if let errorCount { return errorCount }
        guard let last = history?.checks.first, last.status == status else { return nil }
        return last.errorCount
    }
}

extension ArrayStatusQuery.ArrayState {
    var title: LocalizedStringKey {
        switch self {
        case .started: "Started"
        case .stopped: "Stopped"
        case .newArray: "New Array"
        case .rebuildingDisk: "Rebuilding a Disk"
        case .disabledDisk: "Disk Disabled"
        case .swappedDisabledDisk: "Disabled Disk Replaced"
        case .invalidExpansion: "Invalid Expansion"
        case .parityNotBiggest: "Parity Disk Too Small"
        case .tooManyMissingDisks: "Too Many Missing Disks"
        case .newDiskTooSmall: "New Disk Too Small"
        case .noDataDisks: "No Data Disks"
        case .unknown: "Unknown Status"
        }
    }

    var color: Color {
        switch self {
        case .started: .green
        case .newArray, .rebuildingDisk, .unknown: .orange
        case .stopped, .disabledDisk, .swappedDisabledDisk, .invalidExpansion, .parityNotBiggest,
            .tooManyMissingDisks, .newDiskTooSmall, .noDataDisks:
            .red
        }
    }
}
