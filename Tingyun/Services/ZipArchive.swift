import Foundation

// MARK: - 错误

enum ZipError: LocalizedError {
    case cannotCreateArchive
    case writeFailed
    case invalidArchive
    case unsupportedCompression(Int)
    case encryptedArchive
    case corruptedEntry(String)
    case unsafePath(String)
    case tooLarge

    var errorDescription: String? {
        switch self {
        case .cannotCreateArchive: return "无法创建归档文件"
        case .writeFailed: return "写入归档文件失败"
        case .invalidArchive: return "文件不是有效的 .tingyun 归档"
        case .unsupportedCompression(let method): return "归档使用了不支持的压缩方式（\(method)），请使用停云导出的原始文件"
        case .encryptedArchive: return "归档已加密，暂不支持导入"
        case .corruptedEntry(let name): return "归档中的文件已损坏：\(name)"
        case .unsafePath(let path): return "归档包含不安全的路径：\(path)"
        case .tooLarge: return "归档内容过大，超出支持范围"
        }
    }
}

// MARK: - CRC32

enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index -> UInt32 in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value & 1) == 1 ? (0xEDB88320 ^ (value >> 1)) : (value >> 1)
        }
        return value
    }

    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        update(&crc, data: data)
        return crc ^ 0xFFFFFFFF
    }

    static func update(_ crc: inout UInt32, data: Data) {
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
    }
}

// MARK: - 小端读写

extension Data {
    mutating func appendLE(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
    }

    mutating func appendLE(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }

    func leUInt16(_ offset: Int) -> UInt16? {
        guard offset >= 0, offset + 2 <= count else { return nil }
        return UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func leUInt32(_ offset: Int) -> UInt32? {
        guard offset >= 0, offset + 4 <= count else { return nil }
        let value = UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
        return value
    }
}

// MARK: - 写入（仅 stored，无压缩；足够可靠且不依赖第三方库）

struct ZipEntry {
    let path: String
    let data: Data?
    let fileURL: URL?
    let modified: Date

    init(path: String, data: Data, modified: Date = Date()) {
        self.path = path
        self.data = data
        self.fileURL = nil
        self.modified = modified
    }

    init(path: String, fileURL: URL, modified: Date = Date()) {
        self.path = path
        self.data = nil
        self.fileURL = fileURL
        self.modified = modified
    }
}

final class ZipWriter {
    private struct CentralRecord {
        let name: Data
        let crc: UInt32
        let size: UInt32
        let localOffset: UInt32
        let dosTime: UInt16
        let dosDate: UInt16
    }

    private let handle: FileHandle
    private var offset: UInt64 = 0
    private var records: [CentralRecord] = []
    private var isClosed = false

    private init(url: URL) throws {
        let fm = FileManager.default
        try? fm.removeItem(at: url)
        guard fm.createFile(atPath: url.path, contents: nil) else {
            throw ZipError.cannotCreateArchive
        }
        do {
            handle = try FileHandle(forWritingTo: url)
        } catch {
            throw ZipError.cannotCreateArchive
        }
    }

    deinit {
        if !isClosed {
            try? handle.close()
        }
    }

    static func write(entries: [ZipEntry], to url: URL) throws {
        let writer = try ZipWriter(url: url)
        do {
            for entry in entries {
                try writer.add(entry)
            }
            try writer.finish()
        } catch {
            writer.abort(url: url)
            throw error
        }
    }

    private func abort(url: URL) {
        if !isClosed {
            try? handle.close()
            isClosed = true
        }
        try? FileManager.default.removeItem(at: url)
    }

    private func add(_ entry: ZipEntry) throws {
        let path = Self.normalizedPath(entry.path)
        let nameData = Data(path.utf8)
        guard !path.isEmpty, nameData.count <= Int(UInt16.max) else {
            throw ZipError.unsafePath(entry.path)
        }

        var crc: UInt32 = 0xFFFFFFFF
        var size: UInt64 = 0
        let sourceHandle: FileHandle?

        if let data = entry.data {
            sourceHandle = nil
            size = UInt64(data.count)
            crc = CRC32.checksum(data)
        } else if let fileURL = entry.fileURL {
            let fh: FileHandle
            do {
                fh = try FileHandle(forReadingFrom: fileURL)
            } catch {
                throw ZipError.writeFailed
            }
            sourceHandle = fh
            do {
                while true {
                    let chunk = try fh.read(upToCount: 64 * 1024) ?? Data()
                    if chunk.isEmpty { break }
                    size += UInt64(chunk.count)
                    guard size <= UInt64(UInt32.max) else { throw ZipError.tooLarge }
                    CRC32.update(&crc, data: chunk)
                }
                try fh.seek(toOffset: 0)
            } catch let error as ZipError {
                try? fh.close()
                throw error
            } catch {
                try? fh.close()
                throw ZipError.writeFailed
            }
            crc ^= 0xFFFFFFFF
        } else {
            throw ZipError.writeFailed
        }
        defer { try? sourceHandle?.close() }

        guard size <= UInt64(UInt32.max), offset <= UInt64(UInt32.max) else {
            throw ZipError.tooLarge
        }

        let (dosTime, dosDate) = Self.dosDateTime(entry.modified)
        let localOffset = offset
        var localHeader = Data()
        localHeader.appendLE(UInt32(0x04034b50))
        localHeader.appendLE(UInt16(20))          // version needed
        localHeader.appendLE(UInt16(0x0800))      // UTF-8 file name flag
        localHeader.appendLE(UInt16(0))           // stored
        localHeader.appendLE(dosTime)
        localHeader.appendLE(dosDate)
        localHeader.appendLE(crc)
        localHeader.appendLE(UInt32(size))
        localHeader.appendLE(UInt32(size))
        localHeader.appendLE(UInt16(nameData.count))
        localHeader.appendLE(UInt16(0))
        try write(localHeader)
        try write(nameData)

        let dataStart = offset
        if let data = entry.data {
            try write(data)
        } else if let sourceHandle {
            do {
                while true {
                    let chunk = try sourceHandle.read(upToCount: 64 * 1024) ?? Data()
                    if chunk.isEmpty { break }
                    try write(chunk)
                }
            } catch let error as ZipError {
                throw error
            } catch {
                throw ZipError.writeFailed
            }
        }
        guard offset - dataStart == size else {
            throw ZipError.writeFailed
        }

        records.append(CentralRecord(
            name: nameData,
            crc: crc,
            size: UInt32(size),
            localOffset: UInt32(localOffset),
            dosTime: dosTime,
            dosDate: dosDate
        ))
    }

    private func finish() throws {
        guard records.count <= Int(UInt16.max), offset <= UInt64(UInt32.max) else {
            throw ZipError.tooLarge
        }
        let centralStart = offset
        for record in records {
            var header = Data()
            header.appendLE(UInt32(0x02014b50))
            header.appendLE(UInt16(20))          // version made by
            header.appendLE(UInt16(20))          // version needed
            header.appendLE(UInt16(0x0800))      // UTF-8 flag
            header.appendLE(UInt16(0))           // stored
            header.appendLE(record.dosTime)
            header.appendLE(record.dosDate)
            header.appendLE(record.crc)
            header.appendLE(record.size)
            header.appendLE(record.size)
            header.appendLE(UInt16(record.name.count))
            header.appendLE(UInt16(0))           // extra length
            header.appendLE(UInt16(0))           // comment length
            header.appendLE(UInt16(0))           // disk number start
            header.appendLE(UInt16(0))           // internal attributes
            header.appendLE(UInt32(0))           // external attributes
            header.appendLE(record.localOffset)
            try write(header)
            try write(record.name)
        }
        let centralSize = offset - centralStart
        guard centralSize <= UInt64(UInt32.max) else {
            throw ZipError.tooLarge
        }

        var eocd = Data()
        eocd.appendLE(UInt32(0x06054b50))
        eocd.appendLE(UInt16(0))                 // disk number
        eocd.appendLE(UInt16(0))                 // central directory start disk
        eocd.appendLE(UInt16(records.count))
        eocd.appendLE(UInt16(records.count))
        eocd.appendLE(UInt32(centralSize))
        eocd.appendLE(UInt32(centralStart))
        eocd.appendLE(UInt16(0))                 // comment length
        try write(eocd)

        try? handle.synchronize()
        try? handle.close()
        isClosed = true
    }

    private func write(_ data: Data) throws {
        do {
            try handle.write(contentsOf: data)
        } catch {
            throw ZipError.writeFailed
        }
        offset += UInt64(data.count)
    }

    private static func normalizedPath(_ path: String) -> String {
        var value = path.replacingOccurrences(of: "\\", with: "/")
        while value.hasPrefix("/") {
            value.removeFirst()
        }
        return value
    }

    private static func dosDateTime(_ date: Date) -> (UInt16, UInt16) {
        let calendar = Calendar(identifier: .gregorian)
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, min(2107, parts.year ?? 2024))
        let month = max(1, min(12, parts.month ?? 1))
        let day = max(1, min(31, parts.day ?? 1))
        let hour = max(0, min(23, parts.hour ?? 0))
        let minute = max(0, min(59, parts.minute ?? 0))
        let second = max(0, min(59, parts.second ?? 0))
        let dosDate = UInt16(((year - 1980) << 9) | (month << 5) | day)
        let dosTime = UInt16((hour << 11) | (minute << 5) | (second / 2))
        return (dosTime, dosDate)
    }
}

// MARK: - 读取（支持 stored 归档，带 CRC 与路径安全校验）

enum ZipReader {
    private struct Entry {
        let path: String
        let method: UInt16
        let crc: UInt32
        let compressedSize: UInt64
        let uncompressedSize: UInt64
        let localHeaderOffset: UInt64
    }

    /// 把归档解压到指定目录，返回成功写出的相对路径列表。
    static func extractAll(from archiveURL: URL, to destinationDirectory: URL, progress: ((Double) -> Void)? = nil) throws -> [String] {
        let fm = FileManager.default
        let handle: FileHandle
        do {
            handle = try FileHandle(forReadingFrom: archiveURL)
        } catch {
            throw ZipError.invalidArchive
        }
        defer { try? handle.close() }

        let fileSize: UInt64
        do {
            fileSize = try handle.seekToEnd()
        } catch {
            throw ZipError.invalidArchive
        }
        guard fileSize >= 22 else { throw ZipError.invalidArchive }

        // 1. 定位 EOCD
        let tailLength = Int(min(fileSize, 65_557))
        do {
            try handle.seek(toOffset: fileSize - UInt64(tailLength))
        } catch {
            throw ZipError.invalidArchive
        }
        guard let tail = try? handle.read(upToCount: tailLength), tail.count == tailLength else {
            throw ZipError.invalidArchive
        }

        var eocdIndex = -1
        var scan = tail.count - 22
        while scan >= 0 {
            if tail[scan] == 0x50, tail[scan + 1] == 0x4B, tail[scan + 2] == 0x05, tail[scan + 3] == 0x06 {
                if let commentLength = tail.leUInt16(scan + 20), scan + 22 + Int(commentLength) <= tail.count {
                    eocdIndex = scan
                    break
                }
            }
            scan -= 1
        }
        guard eocdIndex >= 0 else { throw ZipError.invalidArchive }

        guard let diskNumber = tail.leUInt16(eocdIndex + 4), diskNumber == 0,
              let centralDisk = tail.leUInt16(eocdIndex + 6), centralDisk == 0,
              let entriesOnDisk = tail.leUInt16(eocdIndex + 8),
              let totalEntries = tail.leUInt16(eocdIndex + 10),
              let centralSize = tail.leUInt32(eocdIndex + 12),
              let centralOffset = tail.leUInt32(eocdIndex + 16),
              entriesOnDisk == totalEntries,
              totalEntries != 0xFFFF,
              UInt64(centralSize) <= 64 * 1024 * 1024,
              UInt64(centralOffset) + UInt64(centralSize) <= fileSize else {
            throw ZipError.invalidArchive
        }

        // 2. 读取中央目录
        do {
            try handle.seek(toOffset: UInt64(centralOffset))
        } catch {
            throw ZipError.invalidArchive
        }
        guard let centralData = try? handle.read(upToCount: Int(centralSize)), centralData.count == Int(centralSize) else {
            throw ZipError.invalidArchive
        }

        var entries: [Entry] = []
        var cursor = 0
        let centralCount = centralData.count
        while cursor + 46 <= centralCount {
            guard centralData.leUInt32(cursor) == 0x02014b50 else { throw ZipError.invalidArchive }
            let flags = centralData.leUInt16(cursor + 8) ?? 0
            let method = centralData.leUInt16(cursor + 10) ?? 0
            let crc = centralData.leUInt32(cursor + 16) ?? 0
            let compressedSize = UInt64(centralData.leUInt32(cursor + 20) ?? 0)
            let uncompressedSize = UInt64(centralData.leUInt32(cursor + 24) ?? 0)
            let nameLength = Int(centralData.leUInt16(cursor + 28) ?? 0)
            let extraLength = Int(centralData.leUInt16(cursor + 30) ?? 0)
            let commentLength = Int(centralData.leUInt16(cursor + 32) ?? 0)
            let localOffset = UInt64(centralData.leUInt32(cursor + 42) ?? 0)

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLength
            let next = nameEnd + extraLength + commentLength
            guard nameLength > 0, next <= centralCount else { throw ZipError.invalidArchive }
            let nameData = centralData.subdata(in: nameStart..<nameEnd)
            let name = String(data: nameData, encoding: .utf8)
                ?? String(data: nameData, encoding: .isoLatin1)
                ?? ""
            guard !name.isEmpty else { throw ZipError.invalidArchive }
            if flags & 0x0001 != 0 { throw ZipError.encryptedArchive }

            entries.append(Entry(
                path: name,
                method: method,
                crc: crc,
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: localOffset
            ))
            cursor = next
        }
        guard entries.count == Int(totalEntries) else { throw ZipError.invalidArchive }

        // 3. 逐个解压
        if fm.fileExists(atPath: destinationDirectory.path) {
            try? fm.removeItem(at: destinationDirectory)
        }
        do {
            try fm.createDirectory(at: destinationDirectory, withIntermediateDirectories: true)
        } catch {
            throw ZipError.writeFailed
        }

        var extracted: [String] = []
        let total = max(entries.count, 1)
        for (index, entry) in entries.enumerated() {
            let normalized = entry.path.replacingOccurrences(of: "\\", with: "/")
            // 忽略目录项与 macOS 附加文件
            if normalized.hasSuffix("/") { continue }
            let components = try safeComponents(normalized)
            if components.first == "__MACOSX" || components.last == ".DS_Store" { continue }

            guard entry.method == 0 else { throw ZipError.unsupportedCompression(Int(entry.method)) }
            guard entry.compressedSize == entry.uncompressedSize else { throw ZipError.corruptedEntry(entry.path) }
            guard entry.localHeaderOffset + 30 <= fileSize else { throw ZipError.corruptedEntry(entry.path) }

            do {
                try handle.seek(toOffset: entry.localHeaderOffset)
            } catch {
                throw ZipError.corruptedEntry(entry.path)
            }
            guard let local = try? handle.read(upToCount: 30),
                  local.count == 30,
                  local.leUInt32(0) == 0x04034b50,
                  let localNameLength = local.leUInt16(26),
                  let localExtraLength = local.leUInt16(28) else {
                throw ZipError.corruptedEntry(entry.path)
            }
            let dataOffset = entry.localHeaderOffset + 30 + UInt64(localNameLength) + UInt64(localExtraLength)
            guard dataOffset + entry.compressedSize <= fileSize else { throw ZipError.corruptedEntry(entry.path) }
            do {
                try handle.seek(toOffset: dataOffset)
            } catch {
                throw ZipError.corruptedEntry(entry.path)
            }

            var outputURL = destinationDirectory
            for component in components {
                outputURL.appendPathComponent(component)
            }
            let parent = outputURL.deletingLastPathComponent()
            do {
                try fm.createDirectory(at: parent, withIntermediateDirectories: true)
            } catch {
                throw ZipError.writeFailed
            }
            _ = fm.createFile(atPath: outputURL.path, contents: nil)
            guard let outputHandle = try? FileHandle(forWritingTo: outputURL) else { throw ZipError.writeFailed }

            var crc: UInt32 = 0xFFFFFFFF
            var remaining = entry.compressedSize
            do {
                while remaining > 0 {
                    let chunkSize = Int(min(UInt64(64 * 1024), remaining))
                    guard let chunk = try handle.read(upToCount: chunkSize), !chunk.isEmpty else {
                        throw ZipError.corruptedEntry(entry.path)
                    }
                    CRC32.update(&crc, data: chunk)
                    try outputHandle.write(contentsOf: chunk)
                    remaining -= UInt64(chunk.count)
                }
                try outputHandle.close()
            } catch let error as ZipError {
                try? outputHandle.close()
                throw error
            } catch {
                try? outputHandle.close()
                throw ZipError.writeFailed
            }

            let finalCRC = crc ^ 0xFFFFFFFF
            guard finalCRC == entry.crc else {
                try? fm.removeItem(at: outputURL)
                throw ZipError.corruptedEntry(entry.path)
            }
            extracted.append(components.joined(separator: "/"))
            progress?(Double(index + 1) / Double(total))
        }
        return extracted
    }

    private static func safeComponents(_ raw: String) throws -> [String] {
        guard !raw.hasPrefix("/"), !raw.contains("\0") else { throw ZipError.unsafePath(raw) }
        let parts = raw.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard !parts.isEmpty else { throw ZipError.unsafePath(raw) }
        for part in parts {
            if part == "." || part == ".." || part.contains(":") {
                throw ZipError.unsafePath(raw)
            }
        }
        return parts
    }
}
