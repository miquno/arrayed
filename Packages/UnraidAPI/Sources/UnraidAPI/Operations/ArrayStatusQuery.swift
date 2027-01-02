import Foundation

/// Reads the array's state and capacity, its disks, the pools' disks, and the parity check.
///
/// Needs `ARRAY:READ_ANY`. Answered from the server's cached state, so it does not wake sleeping disks.
public struct ArrayStatusQuery: QueryOperation {
    public static let operationName = "ArrayedArrayStatus"
    public static let document = """
        query ArrayedArrayStatus {
          array {
            state
            capacity { kilobytes { used total } }
            parityCheckStatus { status progress speed date duration errors }
            boot { ...ArrayedDisk }
            parities { ...ArrayedDisk }
            disks { ...ArrayedDisk }
            caches { ...ArrayedDisk }
          }
        }
        fragment ArrayedDisk on ArrayDisk {
          id name device size status temp warning critical numErrors fsType fsSize fsUsed rotational isSpinning
        }
        """

    public var variables: NoVariables { NoVariables() }

    public init() {}

    public struct Response: Decodable, Sendable, Equatable, RedactedModel {
        public let state: ArrayState
        /// Used space on all data disks, without parity and pools.
        public let usedBytes: Int64?
        /// Size of all data disks, without parity and pools.
        public let totalBytes: Int64?
        public let parityCheck: ParityCheck
        public let boot: Disk?
        public let parities: [Disk]
        public let disks: [Disk]
        /// The disks of all pools.
        public let caches: [Disk]

        private enum Keys: String, CodingKey {
            case array, state, capacity, kilobytes, used, total, parityCheckStatus, boot, parities, disks, caches
        }

        public init(from decoder: any Decoder) throws {
            let root = try decoder.container(keyedBy: Keys.self)
            let array = try root.nestedContainer(keyedBy: Keys.self, forKey: .array)
            state = try array.decode(ArrayState.self, forKey: .state)
            let capacity = try array.nestedContainer(keyedBy: Keys.self, forKey: .capacity)
            let space = try capacity.nestedContainer(keyedBy: Keys.self, forKey: .kilobytes)
            usedBytes = try space.decodeBytes(in: .kilobytes, forKey: .used)
            totalBytes = try space.decodeBytes(in: .kilobytes, forKey: .total)
            parityCheck = try array.decode(ParityCheck.self, forKey: .parityCheckStatus)
            boot = try array.decodeIfPresent(Disk.self, forKey: .boot)
            parities = try array.decodeList(of: Disk.self, forKey: .parities)
            disks = try array.decodeList(of: Disk.self, forKey: .disks)
            caches = try array.decodeList(of: Disk.self, forKey: .caches)
        }
    }

    public enum ArrayState: String, UnknownCaseDecodable {
        case started = "STARTED"
        case stopped = "STOPPED"
        case newArray = "NEW_ARRAY"
        case rebuildingDisk = "RECON_DISK"
        case disabledDisk = "DISABLE_DISK"
        case swappedDisabledDisk = "SWAP_DSBL"
        case invalidExpansion = "INVALID_EXPANSION"
        case parityNotBiggest = "PARITY_NOT_BIGGEST"
        case tooManyMissingDisks = "TOO_MANY_MISSING_DISKS"
        case newDiskTooSmall = "NEW_DISK_TOO_SMALL"
        case noDataDisks = "NO_DATA_DISKS"
        case unknown
    }

    /// The running parity check, or the last one.
    public struct ParityCheck: Decodable, Sendable, Equatable, RedactedModel {
        public enum Status: String, UnknownCaseDecodable {
            case neverRun = "NEVER_RUN"
            case running = "RUNNING"
            case paused = "PAUSED"
            case completed = "COMPLETED"
            case cancelled = "CANCELLED"
            case failed = "FAILED"
            case unknown
        }

        public let status: Status
        /// 0 through 100.
        public let progressPercent: Int?
        /// `nil` unless a check is running.
        public let megabytesPerSecond: Int?
        public let startDate: Date?
        public let durationSeconds: Int?
        /// `nil` if the server does not report it.
        public let errorCount: Int?

        private enum Keys: String, CodingKey {
            case status, progress, speed, date, duration, errors
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            status = try container.decode(Status.self, forKey: .status)
            progressPercent = try container.decodeIfPresent(Int.self, forKey: .progress).map { min(100, max(0, $0)) }
            let speed = try container.decodeIfPresent(String.self, forKey: .speed).flatMap { Int($0) }
            megabytesPerSecond = status == .running ? speed : nil
            startDate = try container.decodeDate(forKey: .date)
            durationSeconds = try container.decodeIfPresent(Int.self, forKey: .duration)
            errorCount = try container.decodeIfPresent(Int.self, forKey: .errors)
        }
    }

    public struct Disk: Decodable, Sendable, Equatable, Identifiable, RedactedModel {
        public enum Status: String, UnknownCaseDecodable {
            case healthy = "DISK_OK"
            case notPresent = "DISK_NP"
            case missing = "DISK_NP_MISSING"
            case invalid = "DISK_INVALID"
            case wrong = "DISK_WRONG"
            case disabled = "DISK_DSBL"
            case disabledNotPresent = "DISK_NP_DSBL"
            case disabledNew = "DISK_DSBL_NEW"
            case new = "DISK_NEW"
            case unknown
        }

        /// Contains the disk's serial number. Never show or log it.
        public let id: ServerText
        public let name: ServerText?
        /// The device name, such as `sdb`.
        public let device: ServerText?
        public let sizeBytes: Int64?
        public let status: Status?
        /// `nil` if unknown, for example while the disk sleeps.
        public let temperatureCelsius: Int?
        /// The used share of the file system, in percent, from which the server warns. `nil` if the server's default applies.
        public let warningUsagePercent: Int?
        /// Like ``warningUsagePercent``, for the critical level.
        public let criticalUsagePercent: Int?
        public let errorCount: Int64?
        public let fileSystem: ServerText?
        public let fileSystemSizeBytes: Int64?
        public let fileSystemUsedBytes: Int64?
        public let isRotational: Bool?
        public let isSpinning: Bool?

        private enum Keys: String, CodingKey {
            case id, name, device, size, status, temp, warning, critical, numErrors, fsType, fsSize, fsUsed, rotational
            case isSpinning
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: Keys.self)
            id = try container.decode(ServerText.self, forKey: .id)
            name = try container.decodeIfPresent(ServerText.self, forKey: .name)
            device = try container.decodeIfPresent(ServerText.self, forKey: .device)
            // The API mixes units: the disk's size is in KiB, file system sizes are in KB.
            sizeBytes = try container.decodeBytes(in: .kibibytes, forKey: .size)
            status = try container.decodeIfPresent(Status.self, forKey: .status)
            temperatureCelsius = try container.decodeIfPresent(Int.self, forKey: .temp)
            warningUsagePercent = try container.decodeIfPresent(Int.self, forKey: .warning)
            criticalUsagePercent = try container.decodeIfPresent(Int.self, forKey: .critical)
            errorCount = try container.decodeIfPresent(WireInteger.self, forKey: .numErrors)?.value
            fileSystem = try container.decodeIfPresent(ServerText.self, forKey: .fsType)
            fileSystemSizeBytes = try container.decodeBytes(in: .kilobytes, forKey: .fsSize)
            fileSystemUsedBytes = try container.decodeBytes(in: .kilobytes, forKey: .fsUsed)
            isRotational = try container.decodeIfPresent(Bool.self, forKey: .rotational)
            isSpinning = try container.decodeIfPresent(Bool.self, forKey: .isSpinning)
        }
    }
}
