import Foundation
import Testing
@testable import FreeSklCore

@Test func averageIgnoresNonNumeric() {
    let marks = [MarkValue(raw: "8", kind: .single), MarkValue(raw: "н", kind: .absent), MarkValue(raw: "6", kind: .single)]
    #expect(GradeAnalytics.average(marks) == 7.0)
    let a = GradeAnalytics.analyze(marks: marks, target: 7)
    #expect(a.average == 7.0 && a.numericCount == 2 && a.totalMarkCount == 3 && a.neededToReach == 0)
}

@Test func doubleIsTwoMarks() {
    let a = GradeAnalytics.analyze(marks: [MarkValue(raw: "5/4", kind: .double)], target: 5)
    #expect(a.average == 4.5 && a.numericCount == 2 && a.totalMarkCount == 1)
}

@Test func emptyHasNilAverage() {
    let a = GradeAnalytics.analyze(marks: [], target: 7)
    #expect(a.average == nil && a.numericCount == 0 && a.totalMarkCount == 0 && a.neededToReach == 1)
}
