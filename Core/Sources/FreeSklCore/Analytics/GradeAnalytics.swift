import Foundation

public enum GradeAnalytics {
    public static func numericValues(_ marks: [MarkValue]) -> [Int] {
        marks.flatMap(\.numeric)
    }

    public static func average(_ marks: [MarkValue]) -> Double? {
        let values = numericValues(marks)
        guard !values.isEmpty else { return nil }
        let sum = values.reduce(0, +)
        return Double(sum) / Double(values.count)
    }

    public static func neededToReach(values: [Int], target: Int, assumedMark: Int = 10) -> Int? {
        guard !values.isEmpty else {
            return assumedMark >= target ? 1 : nil
        }
        let n = values.count
        let sum = values.reduce(0, +)
        let required = target * n
        if sum >= required { return 0 }
        guard assumedMark > target else { return nil }
        let numerator = required - sum
        let denominator = assumedMark - target
        return (numerator + denominator - 1) / denominator
    }

    public static func analyze(marks: [MarkValue], target: Int, assumedMark: Int = 10) -> SubjectAnalytics {
        let values = numericValues(marks)
        return SubjectAnalytics(
            average: average(marks),
            numericCount: values.count,
            totalMarkCount: marks.count,
            neededToReach: neededToReach(values: values, target: target, assumedMark: assumedMark)
        )
    }
}
