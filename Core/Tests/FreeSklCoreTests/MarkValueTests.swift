import Foundation
import Testing
@testable import FreeSklCore

@Test func parseSingle() {
    #expect(MarkValue(raw: "7", kind: .single).numeric == [7])
}
@Test func parseDouble() {
    #expect(MarkValue(raw: "5/4", kind: .double).numeric == [5, 4])
}
@Test func nonNumericHasNoValues() {
    #expect(MarkValue(raw: "н", kind: .absent).numeric.isEmpty)
    #expect(!MarkValue(raw: "н", kind: .absent).isNumeric)
}
@Test func outOfRangeDropped() {
    #expect(MarkValue(raw: "12", kind: .single).numeric.isEmpty)
}
@Test func unknownKindDecodesToUnknown() throws {
    let kind = try JSONDecoder().decode(MarkKind.self, from: Data("\"WEIRD\"".utf8))
    #expect(kind == .unknown)
}

@Test func periodDecodesUpperSnakeRawValues() throws {
    let expected: [(String, Period)] = [
        ("FIRST_QUARTER", .firstQuarter),
        ("SECOND_QUARTER", .secondQuarter),
        ("THIRD_QUARTER", .thirdQuarter),
        ("FOURTH_QUARTER", .fourthQuarter),
        ("EXAM", .exam),
        ("YEAR", .year),
    ]
    for (raw, period) in expected {
        let decoded = try JSONDecoder().decode(Period.self, from: Data("\"\(raw)\"".utf8))
        #expect(decoded == period)
    }
}

@Test func periodAllCasesRoundTripViaCodable() throws {
    for period in Period.allCases {
        let data = try JSONEncoder().encode(period)
        let decoded = try JSONDecoder().decode(Period.self, from: data)
        #expect(decoded == period)
    }
}
