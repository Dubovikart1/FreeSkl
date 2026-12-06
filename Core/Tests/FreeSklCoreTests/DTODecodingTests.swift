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

@Test func decodesNumericTimestampsAndSectionTitle() throws {
    let weekJSON = Data(#"""
    [{"uuid":"w1","summary":"2 - 8 декабря","start_ts":1764892800000,"end_ts":1765497599000}]
    """#.utf8)
    let week = try makeDecoder().decode([WeekActivityDTO].self, from: weekJSON)[0]
    #expect(week.startTs == "1764892800000")
    #expect(week.endTs == "1765497599000")

    let activityJSON = Data(#"""
    [{"type":"QUARTER","title":"II четверть","start_date":1764547200000,"end_date":1770326399000}]
    """#.utf8)
    let activity = try makeDecoder().decode([TimeActivityDTO].self, from: activityJSON)[0]
    #expect(activity.startDate == "1764547200000")
    #expect(activity.endDate == "1770326399000")

    let dayJSON = Data(#"""
    [{"day_of_week":1,"date":1764892800000,"slots":[{"number":1,"section_title":"Химия","topic":"Кислоты"}]}]
    """#.utf8)
    let day = try makeDecoder().decode([DiaryDayDTO].self, from: dayJSON)[0]
    #expect(day.date == "1764892800000")
    #expect(day.slots[0].subjectTitle == "Химия")
}

@Test func decodesClassesByDateUUIDStrings() throws {
    let json = Data(#"""
    {
      "classes": [{"uuid": "class-1", "name": "7А"}],
      "classes_by_date": {"2025-12-01": ["class-1"]}
    }
    """#.utf8)

    let response = try makeDecoder().decode(ClassesResponseDTO.self, from: json)

    #expect(response.classes?.first?.uuid == "class-1")
    #expect(response.classesByDate?["2025-12-01"]?.first?.uuid == "class-1")
}

@Test func decodesNumericClassUUIDs() throws {
    let json = Data(#"""
    {
      "classes": [{"uuid": 123, "name": "7А"}],
      "classes_by_date": {"2025-12-01": [123]}
    }
    """#.utf8)

    let response = try makeDecoder().decode(ClassesResponseDTO.self, from: json)

    #expect(response.classes?.first?.uuid == "123")
    #expect(response.classesByDate?["2025-12-01"]?.first?.uuid == "123")
}

@Test func decodesSubjectTitlesFromAlternativeFields() throws {
    let json = Data(#"""
    [
      {"uuid": "subject-1", "name": "Математика"},
      {"uuid": 42, "title": "Физика"},
      {"id": 7, "subject": "Химия"}
    ]
    """#.utf8)

    let subjects = try makeDecoder().decode([SubjectDTO].self, from: json)

    #expect(subjects[0].subjectTitle == "Математика")
    #expect(subjects[1].subjectTitle == "Физика")
    #expect(subjects[1].uuid == "42")
    #expect(subjects[2].subjectTitle == "Химия")
    #expect(subjects[2].id == "7")

    let encoded = try JSONEncoder().encode(subjects[0])
    let restored = try makeDecoder().decode(SubjectDTO.self, from: encoded)
    #expect(restored.subjectTitle == "Математика")
}

@Test func classesResponseIsCacheCompatible() throws {
    let json = Data(#"""
    {"classes_by_date": {"2025-12-01": [{"uuid": "class-1"}]}}
    """#.utf8)
    let original = try makeDecoder().decode(ClassesResponseDTO.self, from: json)

    let encoded = try JSONEncoder().encode(original)
    let restored = try makeDecoder().decode(ClassesResponseDTO.self, from: encoded)

    #expect(restored.classesByDate?["2025-12-01"]?.first?.uuid == "class-1")
}
