import Foundation

/// A dated ZIP of the family copy: the Read this first file, every yearly notes file, and the typeset booklet.
/// Private notes never enter these files (`FamilyExport` and `Booklet` already keep them out).
public enum BackupArchive {
    public static let bookletFileName = "From My Father.pdf"

    /// "From My Father backup 2026-12-19.zip"
    public static func fileName(on date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return String(format: "From My Father backup %04d-%02d-%02d.zip", year, month, day)
    }

    /// The plain-text family files that belong in a backup. Same contents as the iCloud Drive folder.
    public static func textFiles(for notebook: Notebook) -> [String: String] {
        FamilyExport.files(for: notebook)
    }

    /// Packs named files into a stored (uncompressed) ZIP. Names are sorted so the archive is stable.
    public static func zip(files: [String: Data]) -> Data {
        ZipStore.pack(files)
    }

    /// File names inside a ZIP this type wrote. Used by tests to prove the archive holds the family files.
    public static func entryNames(in zip: Data) -> [String] {
        ZipStore.names(in: zip)
    }

    /// The bytes of one stored entry, or nil if it is missing or the archive is not a stored ZIP.
    public static func entry(_ name: String, in zip: Data) -> Data? {
        ZipStore.entry(name, in: zip)
    }
}

/// A minimal ZIP writer and reader for stored entries. No third-party library, no compression.
enum ZipStore {
    static func pack(_ files: [String: Data]) -> Data {
        var locals = Data()
        var centrals = Data()
        var offset: UInt32 = 0
        for name in files.keys.sorted() {
            let payload = files[name] ?? Data()
            let nameData = Data(name.utf8)
            let crc = CRC32.checksum(payload)
            let size = UInt32(payload.count)

            var local = Data()
            local.append(contentsOf: u32(0x04034b50))
            local.append(contentsOf: u16(20))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u16(0))
            local.append(contentsOf: u32(crc))
            local.append(contentsOf: u32(size))
            local.append(contentsOf: u32(size))
            local.append(contentsOf: u16(UInt16(nameData.count)))
            local.append(contentsOf: u16(0))
            local.append(nameData)
            local.append(payload)

            var central = Data()
            central.append(contentsOf: u32(0x02014b50))
            central.append(contentsOf: u16(20))
            central.append(contentsOf: u16(20))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u32(crc))
            central.append(contentsOf: u32(size))
            central.append(contentsOf: u32(size))
            central.append(contentsOf: u16(UInt16(nameData.count)))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u16(0))
            central.append(contentsOf: u32(0))
            central.append(contentsOf: u32(offset))
            central.append(nameData)

            offset += UInt32(local.count)
            locals.append(local)
            centrals.append(central)
        }

        var end = Data()
        end.append(contentsOf: u32(0x06054b50))
        end.append(contentsOf: u16(0))
        end.append(contentsOf: u16(0))
        end.append(contentsOf: u16(UInt16(files.count)))
        end.append(contentsOf: u16(UInt16(files.count)))
        end.append(contentsOf: u32(UInt32(centrals.count)))
        end.append(contentsOf: u32(offset))
        end.append(contentsOf: u16(0))

        var zip = Data()
        zip.append(locals)
        zip.append(centrals)
        zip.append(end)
        return zip
    }

    static func names(in zip: Data) -> [String] {
        entries(in: zip).map(\.name)
    }

    static func entry(_ name: String, in zip: Data) -> Data? {
        entries(in: zip).first { $0.name == name }?.data
    }

    private struct Entry {
        var name: String
        var data: Data
    }

    private static func entries(in zip: Data) -> [Entry] {
        var found: [Entry] = []
        var cursor = 0
        while cursor + 30 <= zip.count {
            let signature = readU32(zip, cursor)
            if signature == 0x02014b50 || signature == 0x06054b50 { break }
            guard signature == 0x04034b50 else { break }
            let method = readU16(zip, cursor + 8)
            let size = Int(readU32(zip, cursor + 18))
            let nameLen = Int(readU16(zip, cursor + 26))
            let extraLen = Int(readU16(zip, cursor + 28))
            let nameStart = cursor + 30
            let dataStart = nameStart + nameLen + extraLen
            guard method == 0, dataStart + size <= zip.count else { break }
            let name = String(decoding: zip[nameStart..<(nameStart + nameLen)], as: UTF8.self)
            found.append(Entry(name: name, data: zip.subdata(in: dataStart..<(dataStart + size))))
            cursor = dataStart + size
        }
        return found
    }

    private static func u16(_ value: UInt16) -> [UInt8] {
        [UInt8(value & 0xff), UInt8(value >> 8)]
    }

    private static func u32(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xff),
            UInt8((value >> 8) & 0xff),
            UInt8((value >> 16) & 0xff),
            UInt8((value >> 24) & 0xff)
        ]
    }

    private static func readU16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func readU32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}

enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        var crc = UInt32(index)
        for _ in 0..<8 {
            crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1
        }
        return crc
    }

    static func checksum(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        for byte in data {
            crc = table[Int((crc ^ UInt32(byte)) & 0xff)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFFFFFF
    }
}
