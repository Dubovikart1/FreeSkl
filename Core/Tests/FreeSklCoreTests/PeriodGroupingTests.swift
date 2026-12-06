import Foundation
import Testing
@testable import FreeSklCore

private let epoch = Date(timeIntervalSince1970: 0)

private func mark(_ raw: String, _ kind: MarkKind = .single) -> MarkValue {
    MarkValue(raw: raw, kind: kind)
}

private func dated(_ day: Int, _ raw: String, _ kind: MarkKind = .single) -> DatedMark {
    DatedMark(date: Date(timeIntervalSince1970: TimeInterval(day * 86_400)), value: mark(raw, kind))
}

@Test func filterIncludesMarksWithinInclusiveRange() {
    let range = PeriodRange(
        period: .firstQuarter,
        start: Date(timeIntervalSince1970: 86_400),
        end: Date(timeIntervalSince1970: 3 * 86_400)
    )
    let marks = [
        dated(0, "9"),
        dated(1, "8"),
        dated(2, "7"),
        dated(3, "6"),
        dated(4, "5"),
    ]
    let filtered = PeriodGrouping.filter(marks, in: range)
    #expect(filtered == [mark("8"), mark("7"), mark("6")])
}

@Test func subjectSummaryUsesOnlySelectedCurrentMarks() {
    let range = PeriodRange(
        period: .firstQuarter,
        start: Date(timeIntervalSince1970: 86_400),
        end: Date(timeIntervalSince1970: 2 * 86_400)
    )
    let current = [dated(0, "2"), dated(1, "8"), dated(2, "6")]
    let summary = PeriodGrouping.subjectSummary(
        current: current,
        range: range,
        final: [:],
        target: 7
    )
    #expect(summary.analytics.average == 7.0)
    #expect(summary.analytics.numericCount == 2)
    #expect(summary.analytics.totalMarkCount == 2)
    #expect(summary.yearGrade == nil)
}

@Test func subjectSummaryWithoutRangeUsesAllCurrentMarks() {
    let current = [dated(0, "4"), dated(100, "8"), dated(200, "н", .absent)]
    let summary = PeriodGrouping.subjectSummary(
        current: current,
        range: nil,
        final: [:],
        target: 7
    )
    #expect(summary.analytics.average == 6.0)
    #expect(summary.analytics.numericCount == 2)
    #expect(summary.analytics.totalMarkCount == 3)
}

@Test func subjectSummarySeparatesQuarterGradesYearAndExam() {
    let final: [Period: Int] = [
        .firstQuarter: 8,
        .secondQuarter: 7,
        .thirdQuarter: 9,
        .fourthQuarter: 10,
        .exam: 6,
        .year: 8,
    ]
    let summary = PeriodGrouping.subjectSummary(
        current: [dated(0, "8")],
        range: nil,
        final: final,
        target: 7
    )
    #expect(summary.yearGrade == 8)
    #expect(summary.examGrade == 6)
    #expect(summary.quarterGrades == [
        .firstQuarter: 8,
        .secondQuarter: 7,
        .thirdQuarter: 9,
        .fourthQuarter: 10,
    ])
}

@Test func finalGradesMapsKnownPeriodsAndSkipsInvalid() throws {
    let data = Data("""
    {
      "marks": {
        "subject-1": {
          "FIRST_QUARTER": { "mark": "8" },
          "YEAR": { "mark": "9" },
          "FIFTH_QUARTER": { "mark": "10" },
          "SECOND_QUARTER": { "mark": "н" }
        }
      }
    }
    """.utf8)
    let dto = try makeDecoder().decode(FinalMarksDTO.self, from: data)

    let grades = PeriodGrouping.finalGrades(for: "subject-1", in: dto)

    #expect(grades[.firstQuarter] == 8)
    #expect(grades[.year] == 9)
    #expect(grades[.secondQuarter] == nil)
    #expect(grades.count == 2)
}

@Test func finalGradesMissingSubjectIsEmpty() {
    let dto = FinalMarksDTO(marks: nil)
    #expect(PeriodGrouping.finalGrades(for: "missing", in: dto).isEmpty)
}
