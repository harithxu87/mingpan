import Foundation

public struct DiskVolume: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let deviceIdentifier: String
    public let mountPoint: String?
    public let fileSystem: String?
    public let totalBytes: Int64
    public let usedBytes: Int64?
    public let freeBytes: Int64?
    public let isInternal: Bool?
    public let isSolidState: Bool?
    public let isReadOnly: Bool?
    public let containerIdentifier: String?
    public let parentWholeDisk: String?

    public init(
        id: String,
        name: String,
        deviceIdentifier: String,
        mountPoint: String?,
        fileSystem: String?,
        totalBytes: Int64,
        usedBytes: Int64?,
        freeBytes: Int64?,
        isInternal: Bool?,
        isSolidState: Bool?,
        isReadOnly: Bool?,
        containerIdentifier: String?,
        parentWholeDisk: String?
    ) {
        self.id = id
        self.name = name
        self.deviceIdentifier = deviceIdentifier
        self.mountPoint = mountPoint
        self.fileSystem = fileSystem
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
        self.freeBytes = freeBytes
        self.isInternal = isInternal
        self.isSolidState = isSolidState
        self.isReadOnly = isReadOnly
        self.containerIdentifier = containerIdentifier
        self.parentWholeDisk = parentWholeDisk
    }

    public var isSupportVolume: Bool {
        guard let mountPoint else { return false }
        return mountPoint.hasPrefix("/System/Volumes/")
            && mountPoint != "/System/Volumes/Data"
    }

    public var isStartupSystemVolume: Bool {
        mountPoint == "/"
    }

    public var isExternal: Bool {
        guard let mountPoint else { return false }
        return mountPoint.hasPrefix("/Volumes/")
    }

    public var usedFraction: Double {
        guard totalBytes > 0, let usedBytes else { return 0 }
        return min(1, max(0, Double(usedBytes) / Double(totalBytes)))
    }
}

public struct PhysicalDisk: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let deviceIdentifier: String
    public let totalBytes: Int64
    public let busProtocol: String?
    public let isInternal: Bool?
    public let isSolidState: Bool?
    public let isRemovable: Bool?
    public let smartStatus: String?
    public let mediaErrors: Int64?
    public let percentageUsed: Int64?
    public let powerOnHours: Int64?

    public init(
        id: String,
        name: String,
        deviceIdentifier: String,
        totalBytes: Int64,
        busProtocol: String?,
        isInternal: Bool?,
        isSolidState: Bool?,
        isRemovable: Bool?,
        smartStatus: String?,
        mediaErrors: Int64?,
        percentageUsed: Int64?,
        powerOnHours: Int64?
    ) {
        self.id = id
        self.name = name
        self.deviceIdentifier = deviceIdentifier
        self.totalBytes = totalBytes
        self.busProtocol = busProtocol
        self.isInternal = isInternal
        self.isSolidState = isSolidState
        self.isRemovable = isRemovable
        self.smartStatus = smartStatus
        self.mediaErrors = mediaErrors
        self.percentageUsed = percentageUsed
        self.powerOnHours = powerOnHours
    }
}

public struct DiskInventory: Sendable, Equatable {
    public let volumes: [DiskVolume]
    public let physicalDisks: [PhysicalDisk]

    public init(volumes: [DiskVolume], physicalDisks: [PhysicalDisk]) {
        self.volumes = volumes
        self.physicalDisks = physicalDisks
    }
}

public enum DiskServiceError: Error, LocalizedError, Equatable {
    case commandFailed(String)
    case parseFailed

    public var errorDescription: String? {
        switch self {
        case .commandFailed(let message):
            return AppEnvironment.text(
                "磁盘信息读取失败：\(message)",
                "Could not read disk information: \(message)"
            )
        case .parseFailed:
            return AppEnvironment.text(
                "无法解析系统返回的磁盘信息。",
                "Could not parse the disk information returned by the system."
            )
        }
    }
}

public enum DiskService {
    public static let diskUtilityPath = "/System/Applications/Utilities/Disk Utility.app"

    public static func loadInventory() async throws -> DiskInventory {
        let list = try CommandRunner.run(
            executable: "/usr/sbin/diskutil",
            arguments: ["list", "-plist"]
        )
        guard list.terminationStatus == 0 else {
            throw DiskServiceError.commandFailed(list.output.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        let parsed = try parseInventory(listOutput: list.output)

        var physicalDisks: [PhysicalDisk] = []
        for identifier in parsed.physicalDiskIdentifiers {
            if let disk = try? physicalDisk(identifier: identifier) {
                physicalDisks.append(disk)
            }
        }

        return DiskInventory(
            volumes: parsed.volumes.sorted { lhs, rhs in
                if lhs.isSupportVolume != rhs.isSupportVolume {
                    return !lhs.isSupportVolume
                }
                if lhs.isExternal != rhs.isExternal {
                    return lhs.isExternal
                }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            },
            physicalDisks: physicalDisks.sorted {
                $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        )
    }

    public static func physicalDisk(identifier: String) throws -> PhysicalDisk {
        let output = try CommandRunner.run(
            executable: "/usr/sbin/diskutil",
            arguments: ["info", "-plist", identifier]
        )
        guard output.terminationStatus == 0 else {
            throw DiskServiceError.commandFailed(output.output.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return try parsePhysicalDisk(output: output.output)
    }

    /// `diskutil verifyVolume` is read-only. It may scan the volume in live mode.
    public static func verifyJob(for volumeID: String) -> CommandJob {
        CommandJob(
            executable: "/usr/sbin/diskutil",
            arguments: ["verifyVolume", volumeID]
        )
    }

    private static func parseInventory(listOutput: String) throws -> ParsedInventory {
        guard let data = listOutput.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data,
                  options: [],
                  format: nil
              ),
              let root = plist as? [String: Any],
              let entries = root["AllDisksAndPartitions"] as? [[String: Any]]
        else {
            throw DiskServiceError.parseFailed
        }

        var volumes: [DiskVolume] = []
        var physicalDiskIdentifiers: [String] = []

        for entry in entries {
            let containerID = string(entry["DeviceIdentifier"])

            if let apfsVolumes = entry["APFSVolumes"] as? [[String: Any]] {
                for volume in apfsVolumes {
                    if let parsed = parseAPFSVolume(volume, containerID: containerID, container: entry) {
                        volumes.append(parsed)
                    }
                }
            }

            if let partitions = entry["Partitions"] as? [[String: Any]], !partitions.isEmpty {
                if let diskID = containerID, isWholeDiskEntry(entry, identifier: diskID) {
                    physicalDiskIdentifiers.append(diskID)
                }
                for partition in partitions {
                    if let parsed = parsePartitionVolume(partition, container: entry) {
                        volumes.append(parsed)
                    }
                }
            }
        }

        return ParsedInventory(
            volumes: deduplicated(volumes),
            physicalDiskIdentifiers: Array(Set(physicalDiskIdentifiers)).sorted()
        )
    }

    private static func parseAPFSVolume(
        _ volume: [String: Any],
        containerID: String?,
        container: [String: Any]
    ) -> DiskVolume? {
        guard let identifier = string(volume["DeviceIdentifier"]) else { return nil }
        let name = string(volume["VolumeName"])?.nilIfEmpty ?? identifier
        let size = integer(volume["Size"]) ?? 0
        let used = integer(volume["CapacityInUse"])
        let mountPoint = string(volume["MountPoint"])?.nilIfEmpty
        let isInternal = bool(volume["OSInternal"]) ?? bool(container["OSInternal"])
        let snapshots = volume["MountedSnapshots"] as? [[String: Any]] ?? []
        let isReadOnly = !snapshots.isEmpty && mountPoint == "/"
        let physicalStores = container["APFSPhysicalStores"] as? [[String: Any]]
        return DiskVolume(
            id: identifier,
            name: name,
            deviceIdentifier: identifier,
            mountPoint: mountPoint,
            fileSystem: "APFS",
            totalBytes: size,
            usedBytes: used,
            freeBytes: nil,
            isInternal: isInternal,
            isSolidState: nil,
            isReadOnly: isReadOnly,
            containerIdentifier: containerID,
            parentWholeDisk: string(physicalStores?.first?["DeviceIdentifier"])
        )
    }

    private static func parsePartitionVolume(
        _ partition: [String: Any],
        container: [String: Any]
    ) -> DiskVolume? {
        guard let identifier = string(partition["DeviceIdentifier"]) else { return nil }
        let name = string(partition["VolumeName"])?.nilIfEmpty
        let mountPoint = string(partition["MountPoint"])?.nilIfEmpty
        guard name != nil || mountPoint != nil else { return nil }
        let content = string(partition["Content"])
        if content?.hasPrefix("Apple_APFS") == true { return nil }
        return DiskVolume(
            id: identifier,
            name: name ?? identifier,
            deviceIdentifier: identifier,
            mountPoint: mountPoint,
            fileSystem: content,
            totalBytes: integer(partition["Size"]) ?? 0,
            usedBytes: nil,
            freeBytes: nil,
            isInternal: bool(container["OSInternal"]),
            isSolidState: nil,
            isReadOnly: nil,
            containerIdentifier: nil,
            parentWholeDisk: string(container["DeviceIdentifier"])
        )
    }

    private static func parsePhysicalDisk(output: String) throws -> PhysicalDisk {
        guard let data = output.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(
                  from: data,
                  options: [],
                  format: nil
              ),
              let info = plist as? [String: Any],
              let identifier = string(info["DeviceIdentifier"])
        else {
            throw DiskServiceError.parseFailed
        }
        let smart = (info["SMARTDeviceSpecificKeysMayVaryNotGuaranteed"] as? [String: Any]) ?? [:]
        let mediaErrors = max(
            integer(smart["MEDIA_ERRORS_0"]) ?? 0,
            integer(smart["MEDIA_ERRORS_1"]) ?? 0
        )
        return PhysicalDisk(
            id: identifier,
            name: string(info["MediaName"]) ?? identifier,
            deviceIdentifier: identifier,
            totalBytes: integer(info["TotalSize"]) ?? 0,
            busProtocol: string(info["BusProtocol"]),
            isInternal: bool(info["Internal"]),
            isSolidState: bool(info["SolidState"]),
            isRemovable: bool(info["RemovableMedia"]),
            smartStatus: string(info["SMARTStatus"]),
            mediaErrors: smart["MEDIA_ERRORS_0"] != nil || smart["MEDIA_ERRORS_1"] != nil ? mediaErrors : nil,
            percentageUsed: integer(smart["PERCENTAGE_USED"]),
            powerOnHours: integer(smart["POWER_ON_HOURS_0"]) ?? integer(smart["POWER_ON_HOURS_1"])
        )
    }

    private static func isWholeDiskEntry(_ entry: [String: Any], identifier: String) -> Bool {
        if string(entry["DeviceIdentifier"]) != identifier { return false }
        return entry["Partitions"] != nil
    }

    private static func deduplicated(_ volumes: [DiskVolume]) -> [DiskVolume] {
        var seen = Set<String>()
        var result: [DiskVolume] = []
        for volume in volumes {
            guard seen.insert(volume.deviceIdentifier).inserted else { continue }
            result.append(volume)
        }
        return result
    }

    private static func string(_ value: Any?) -> String? {
        guard let string = value as? String, !string.isEmpty else { return nil }
        return string
    }

    private static func integer(_ value: Any?) -> Int64? {
        if let value = value as? Int64 { return value }
        if let value = value as? Int { return Int64(value) }
        if let value = value as? NSNumber { return value.int64Value }
        if let value = value as? String { return Int64(value) }
        return nil
    }

    private static func bool(_ value: Any?) -> Bool? {
        if let value = value as? Bool { return value }
        if let value = value as? NSNumber { return value.boolValue }
        if let value = value as? String {
            switch value.lowercased() {
            case "true", "yes": return true
            case "false", "no": return false
            default: return nil
            }
        }
        return nil
    }
}

private struct ParsedInventory {
    let volumes: [DiskVolume]
    let physicalDiskIdentifiers: [String]
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
