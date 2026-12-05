import Foundation
import Testing
@testable import FreeSklCore

private struct Payload: Codable, Equatable, Sendable {
    let id: String
    let count: Int
}

private func makeTemporaryDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("FreeSklCore-FileCacheTests-\(UUID().uuidString)", isDirectory: true)
    return url
}

@Test func saveAndLoadPreservesValueAndUpdatedAt() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    let updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
    let payload = Payload(id: "abc", count: 3)

    try cache.save(payload, key: "subject-1", at: updatedAt)
    let loaded = try cache.load(Payload.self, key: "subject-1")

    #expect(loaded?.value == payload)
    #expect(loaded?.updatedAt == updatedAt)
}

@Test func loadMissingKeyReturnsNil() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    let loaded = try cache.load(Payload.self, key: "missing")

    #expect(loaded == nil)
}

@Test func evictRemovesStoredEntry() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    let payload = Payload(id: "abc", count: 3)
    try cache.save(payload, key: "subject-1", at: Date(timeIntervalSince1970: 1_700_000_000))

    try cache.evict(key: "subject-1")

    #expect(try cache.load(Payload.self, key: "subject-1") == nil)
}

@Test func newCacheOnSameDirectoryReadsSavedData() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let updatedAt = Date(timeIntervalSince1970: 1_700_000_000)
    let payload = Payload(id: "abc", count: 3)
    try FileCache(directory: directory).save(payload, key: "subject-1", at: updatedAt)

    let reopened = try FileCache(directory: directory).load(Payload.self, key: "subject-1")

    #expect(reopened?.value == payload)
    #expect(reopened?.updatedAt == updatedAt)
}

@Test func keysCannotEscapeDirectory() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    let payload = Payload(id: "abc", count: 3)
    try cache.save(payload, key: "../escape/../../file", at: Date(timeIntervalSince1970: 1_700_000_000))

    let contents = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    #expect(contents.count == 1)
    #expect(try cache.load(Payload.self, key: "../escape/../../file")?.value == payload)
}

@Test func caseVariantKeysDoNotCollide() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    let upper = Payload(id: "upper", count: 1)
    let lower = Payload(id: "lower", count: 2)
    let at = Date(timeIntervalSince1970: 1_700_000_000)

    try cache.save(upper, key: "ABC", at: at)
    try cache.save(lower, key: "abc", at: at)

    #expect(try cache.load(Payload.self, key: "ABC")?.value == upper)
    #expect(try cache.load(Payload.self, key: "abc")?.value == lower)

    let filenames = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    #expect(filenames.count == 2)
    // Sanitization is case-uniform: the two names must differ beyond letter case,
    // so a case-insensitive filesystem (iOS / APFS) cannot merge them.
    #expect(Set(filenames.map { $0.lowercased() }).count == 2)
}

@Test func corruptDataThrows() throws {
    let directory = makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }

    let cache = FileCache(directory: directory)
    try cache.save(Payload(id: "abc", count: 3), key: "subject-1", at: Date(timeIntervalSince1970: 1_700_000_000))

    let file = directory.appendingPathComponent("subject-1.json")
    try Data("not json".utf8).write(to: file)

    #expect(throws: (any Error).self) {
        _ = try cache.load(Payload.self, key: "subject-1")
    }
}
