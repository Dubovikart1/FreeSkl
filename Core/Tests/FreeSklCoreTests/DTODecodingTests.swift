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
