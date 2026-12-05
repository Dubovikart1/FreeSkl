import Foundation
import Testing
@testable import FreeSklCore

@Test func decodesLessons() throws {
    let url = Bundle.module.url(forResource: "lessons", withExtension: "json")!
    let days = try makeDecoder().decode([DiaryDayDTO].self, from: Data(contentsOf: url))
    #expect(days.count == 1)
    #expect(days[0].slots[0].lessonMark?.mark == "5/4")
    #expect(days[0].slots[1].lessonMark?.kind == .absent)
}

@Test func missingFieldsTolerated() throws {
    let json = Data("""
    [{"day_of_week":2,"slots":[{"subject_title":"Химия"}]}]
    """.utf8)
    let days = try makeDecoder().decode([DiaryDayDTO].self, from: json)
    #expect(days[0].slots[0].homework == nil)
}

@Test func diaryDayDTOIsCacheCompatible() throws {
    let url = Bundle.module.url(forResource: "lessons", withExtension: "json")!
    let original = try makeDecoder().decode([DiaryDayDTO].self, from: Data(contentsOf: url))[0]

    let encoded = try JSONEncoder().encode(original)
    let restored = try makeDecoder().decode(DiaryDayDTO.self, from: encoded)

    #expect(restored.slots.count == original.slots.count)
    #expect(restored.slots[0].lessonMark?.mark == original.slots[0].lessonMark?.mark)
    #expect(restored.slots[0].lessonMark?.kind == original.slots[0].lessonMark?.kind)
    #expect(restored.slots[0].homework == original.slots[0].homework)
}

@Test func unknownMarkKindRoundTrips() throws {
    let encoded = try JSONEncoder().encode(MarkKind.unknown)
    let decoded = try makeDecoder().decode(MarkKind.self, from: encoded)
    #expect(decoded == .unknown)
}
