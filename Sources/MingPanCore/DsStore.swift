// The Bud1 /.DS_Store put-back parser is adapted from trash-core
// (SecurityRonin/trash-forensic), Copyright Albert Hui, licensed under
// the Apache License 2.0. See THIRD_PARTY_NOTICES.md and LICENSE-APACHE.
import Foundation

public struct TrashPutBack: Sendable, Equatable {
    public let trashName: String
    public let originalName: String?
    public let originalLocation: String?
    public let originalPath: String?

    public init(
        trashName: String,
        originalName: String?,
        originalLocation: String?,
        originalPath: String?
    ) {
        self.trashName = trashName
        self.originalName = originalName
        self.originalLocation = originalLocation
        self.originalPath = originalPath
    }
}

/// Read-only parser for the Finder put-back records (`ptbN` / `ptbL`) that
/// macOS stores in a Trash folder's `.DS_Store`. Absence of a record is normal.
public enum DsStoreParser {
    private static let headerLength = 36

    public static func putBackRecords(data: Data) -> [TrashPutBack] {
        let bytes = Array(data)
        guard bytes.count >= headerLength else { return [] }
        var cursor = Cursor(bytes: bytes)
        guard let word = cursor.u32(), word == 1,
              let magic = cursor.take(4), magic == Array("Bud1".utf8),
              let rootOffset = cursor.u32(),
              let rootSize = cursor.u32(),
              let rootOffsetCopy = cursor.u32(),
              rootOffset == rootOffsetCopy else {
            return []
        }
        guard let root = block(bytes, offset: rootOffset, size: rootSize) else { return [] }
        var rootCursor = Cursor(bytes: root)
        guard let count = rootCursor.u32().map(Int.init),
              rootCursor.u32() != nil,
              count <= root.count / 4 else {
            return []
        }
        let padded = ((count + 255) / 256) * 256
        var offsets: [UInt32] = []
        offsets.reserveCapacity(count)
        for index in 0..<padded {
            guard let entry = rootCursor.u32() else { return [] }
            if index < count { offsets.append(entry) }
        }
        guard let tocCount = rootCursor.u32().map(Int.init) else { return [] }
        var dsdb: UInt32?
        for _ in 0..<tocCount {
            guard let length = rootCursor.u8().map(Int.init),
                  let name = rootCursor.take(length),
                  let blockID = rootCursor.u32() else {
                return []
            }
            if name == Array("DSDB".utf8) { dsdb = blockID }
        }
        guard let dsdb,
              let master = block(bytes, offsets: offsets, id: dsdb) else {
            return []
        }
        var masterCursor = Cursor(bytes: master)
        guard let rootNode = masterCursor.u32(),
              masterCursor.u32() != nil,
              masterCursor.u32() != nil,
              let nodeCount = masterCursor.u32().map(Int.init) else {
            return []
        }

        var records: [String: (name: String?, location: String?)] = [:]
        var visited = Set<UInt32>()
        var stack = [rootNode]
        let budget = max(nodeCount * 2, 1024)
        while let node = stack.popLast() {
            guard visited.insert(node).inserted else { continue }
            guard visited.count <= budget,
                  let blockData = block(bytes, offsets: offsets, id: node) else {
                return []
            }
            var cursor = Cursor(bytes: blockData)
            guard let nextNode = cursor.u32(),
                  let recordCount = cursor.u32().map(Int.init) else {
                return []
            }
            for _ in 0..<recordCount {
                if nextNode != 0 {
                    guard let child = cursor.u32() else { return [] }
                    stack.append(child)
                }
                guard let record = readRecord(cursor: &cursor) else { return [] }
                if record.code == "ptbN" {
                    records[record.name, default: (nil, nil)].name = record.value
                } else if record.code == "ptbL" {
                    records[record.name, default: (nil, nil)].location = record.value
                }
            }
            if nextNode != 0 { stack.append(nextNode) }
        }

        return records.map { trashName, values in
            let location = values.location.map(normalizeFirmlink)
            let originalPath: String?
            if let location, let name = values.name {
                originalPath = location.hasSuffix("/") ? location + name : location + "/" + name
            } else {
                originalPath = nil
            }
            return TrashPutBack(
                trashName: trashName,
                originalName: values.name,
                originalLocation: values.location,
                originalPath: originalPath
            )
        }
        .sorted { $0.trashName < $1.trashName }
    }

    private static func normalizeFirmlink(_ value: String) -> String {
        let trimmed = value.hasPrefix("/") ? String(value.dropFirst()) : value
        let rest = trimmed.hasPrefix("System/Volumes/Data/")
            ? String(trimmed.dropFirst("System/Volumes/Data/".count))
            : trimmed
        return "/" + rest
    }

    private struct Record {
        let name: String
        let code: String
        let value: String?
    }

    private static func readRecord(cursor: inout Cursor) -> Record? {
        guard let nameLength = cursor.u32().map(Int.init),
              let nameBytes = cursor.take(2 * nameLength) else {
            return nil
        }
        let filename = decodeUTF16BE(nameBytes)
        guard let codeBytes = cursor.take(4),
              let typeBytes = cursor.take(4) else {
            return nil
        }
        guard let value = readValue(cursor: &cursor, type: Array(typeBytes)) else {
            return nil
        }
        return Record(
            name: filename,
            code: String(bytes: codeBytes, encoding: .utf8) ?? "",
            value: value.string
        )
    }

    private struct Value {
        let string: String?
    }

    private static func readValue(cursor: inout Cursor, type: [UInt8]) -> Value? {
        switch String(bytes: type, encoding: .utf8) {
        case "bool":
            guard cursor.take(1) != nil else { return nil }
            return Value(string: nil)
        case "long", "shor", "type":
            guard cursor.take(4) != nil else { return nil }
            return Value(string: nil)
        case "comp", "dutc":
            guard cursor.take(8) != nil else { return nil }
            return Value(string: nil)
        case "blob":
            guard let length = cursor.u32().map(Int.init),
                  cursor.take(length) != nil else {
                return nil
            }
            return Value(string: nil)
        case "ustr":
            guard let length = cursor.u32().map(Int.init),
                  let bytes = cursor.take(2 * length) else {
                return nil
            }
            return Value(string: decodeUTF16BE(bytes))
        default:
            return nil
        }
    }

    private static func decodeUTF16BE(_ bytes: [UInt8]) -> String {
        var units: [UInt16] = []
        units.reserveCapacity(bytes.count / 2)
        var index = 0
        while index + 1 < bytes.count {
            units.append(UInt16(bytes[index]) << 8 | UInt16(bytes[index + 1]))
            index += 2
        }
        return String(decoding: units, as: UTF16.self)
    }

    private static func block(_ data: [UInt8], offsets: [UInt32], id: UInt32) -> [UInt8]? {
        guard Int(id) < offsets.count else { return nil }
        let address = offsets[Int(id)]
        let offset = address & ~UInt32(0x1F)
        let size = UInt32(1) << (address & 0x1F)
        return block(data, offset: offset, size: size)
    }

    private static func block(_ data: [UInt8], offset: UInt32, size: UInt32) -> [UInt8]? {
        let start = Int(offset) + 4
        let end = start + Int(size)
        guard start >= 0, end >= start, end <= data.count else { return nil }
        return Array(data[start..<end])
    }

    private struct Cursor {
        let bytes: [UInt8]
        var position = 0

        mutating func take(_ count: Int) -> [UInt8]? {
            guard count >= 0, position + count <= bytes.count else { return nil }
            let slice = Array(bytes[position..<(position + count)])
            position += count
            return slice
        }

        mutating func u8() -> UInt8? {
            take(1)?.first
        }

        mutating func u32() -> UInt32? {
            guard let value = take(4) else { return nil }
            return (UInt32(value[0]) << 24)
                | (UInt32(value[1]) << 16)
                | (UInt32(value[2]) << 8)
                | UInt32(value[3])
        }
    }
}
