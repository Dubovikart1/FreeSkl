import Foundation

public struct Cached<T: Codable & Sendable>: Codable, Sendable {
    public let value: T
    public let updatedAt: Date

    public init(value: T, updatedAt: Date) {
        self.value = value
        self.updatedAt = updatedAt
    }
}

public final class FileCache: Sendable {
    public let directory: URL

    private var fileManager: FileManager { .default }

    public init(directory: URL) {
        self.directory = directory
    }

    /// Persists `value` under `key`, recording `updatedAt`.
    public func save<T: Codable & Sendable>(_ value: T, key: String, at updatedAt: Date) throws {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let cached = Cached(value: value, updatedAt: updatedAt)
        let data = try Self.makeEncoder().encode(cached)
        try data.write(to: fileURL(for: key), options: .atomic)
    }

    /// Loads the entry for `key`, returning `nil` when it does not exist.
    /// Corrupt data is surfaced as a thrown decoding error.
    public func load<T: Codable & Sendable>(_ type: T.Type, key: String) throws -> Cached<T>? {
        let url = fileURL(for: key)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        return try Self.makeDecoder().decode(Cached<T>.self, from: data)
    }

    /// Removes the entry for `key` if present.
    public func evict(key: String) throws {
        let url = fileURL(for: key)
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }

    /// Maps a key to a filename by percent-encoding every UTF-8 byte outside
    /// `[a-z0-9_-]` as `%XX`. Only lowercase letters are kept literal (uppercase
    /// is encoded too) so filenames are case-uniform: keys `"ABC"` and `"abc"`
    /// map to different files even on case-insensitive filesystems (iOS / APFS).
    /// The mapping is deterministic and injective, and guarantees characters
    /// like `/`, `.` and `..` can never escape the cache directory.
    private func fileURL(for key: String) -> URL {
        var name = ""
        for byte in key.utf8 {
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"),
                 UInt8(ascii: "0")...UInt8(ascii: "9"),
                 UInt8(ascii: "-"), UInt8(ascii: "_"):
                name.append(Character(UnicodeScalar(byte)))
            default:
                name.append(String(format: "%%%02X", byte))
            }
        }
        return directory.appendingPathComponent(name + ".json")
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
