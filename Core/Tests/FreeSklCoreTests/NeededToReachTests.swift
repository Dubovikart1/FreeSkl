import Foundation
import Testing
@testable import FreeSklCore

@Test func oneMarkEnough() { #expect(GradeAnalytics.neededToReach(values: [6, 6], target: 7) == 1) }
@Test func alreadyReached() { #expect(GradeAnalytics.neededToReach(values: [8], target: 7) == 0) }
@Test func impossibleWhenAssumedBelowTarget() { #expect(GradeAnalytics.neededToReach(values: [4], target: 7, assumedMark: 6) == nil) }
@Test func exactBoundaryCeil() { #expect(GradeAnalytics.neededToReach(values: [7, 7, 7], target: 8) == 2) }
@Test func emptyReachable() { #expect(GradeAnalytics.neededToReach(values: [], target: 7) == 1) }
@Test func emptyUnreachable() { #expect(GradeAnalytics.neededToReach(values: [], target: 9, assumedMark: 8) == nil) }
