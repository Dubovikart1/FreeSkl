import Foundation

public struct PeriodRange: Equatable, Sendable {
    public let period: Period
    public let start: Date
    public let end: Date

    public init(period: Period, start: Date, end: Date) {
        self.period = period
        self.start = start
        self.end = end
    }
}

public struct DatedMark: Equatable, Sendable {
    public let date: Date
    public let value: MarkValue

    public init(date: Date, value: MarkValue) {
        self.date = date
        self.value = value
    }
}

public struct SubjectSummary: Equatable, Sendable {
    public let analytics: SubjectAnalytics
    public let quarterGrades: [Period: Int]
    public let yearGrade: Int?
    public let examGrade: Int?

    public init(
        analytics: SubjectAnalytics,
        quarterGrades: [Period: Int],
        yearGrade: Int?,
        examGrade: Int?
    ) {
        self.analytics = analytics
        self.quarterGrades = quarterGrades
        self.yearGrade = yearGrade
        self.examGrade = examGrade
    }
}

public enum PeriodGrouping {
    private static let quarterPeriods: [Period] = [
        .firstQuarter, .secondQuarter, .thirdQuarter, .fourthQuarter,
    ]

    public static func filter(_ marks: [DatedMark], in range: PeriodRange) -> [MarkValue] {
        marks
            .filter { $0.date >= range.start && $0.date <= range.end }
            .map(\.value)
    }

    public static func subjectSummary(
        current: [DatedMark],
        range: PeriodRange?,
        final: [Period: Int],
        target: Int,
        assumedMark: Int = 10
    ) -> SubjectSummary {
        let selectedMarks: [MarkValue]
        if let range {
            selectedMarks = filter(current, in: range)
        } else {
            selectedMarks = current.map(\.value)
        }
        let analytics = GradeAnalytics.analyze(
            marks: selectedMarks,
            target: target,
            assumedMark: assumedMark
        )
        let quarterGrades = final.filter { quarterPeriods.contains($0.key) }
        return SubjectSummary(
            analytics: analytics,
            quarterGrades: quarterGrades,
            yearGrade: final[.year],
            examGrade: final[.exam]
        )
    }

    public static func finalGrades(for subjectId: String, in dto: FinalMarksDTO) -> [Period: Int] {
        guard let subjectMarks = dto.marks?[subjectId] else { return [:] }
        var result: [Period: Int] = [:]
        for (periodString, finalMark) in subjectMarks {
            guard let period = Period(rawValue: periodString) else { continue }
            guard let rawMark = finalMark.mark, let value = Int(rawMark) else { continue }
            result[period] = value
        }
        return result
    }
}
