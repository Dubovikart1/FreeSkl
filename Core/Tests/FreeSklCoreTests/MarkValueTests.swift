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
