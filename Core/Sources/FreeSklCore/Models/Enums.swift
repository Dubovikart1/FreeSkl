import Foundation

public enum MarkKind: String, Sendable, Decodable {
    case single = "SINGLE"
    case double = "DOUBLE"
    case absent = "ABSENT"
    case pass = "PASS"
    case exempt = "EXEMPT"
    case mastered = "MASTERED"
    case notTaken = "NOT_TAKEN"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = MarkKind(rawValue: raw) ?? .unknown
    }
}

public enum Period: String, Codable, Sendable, CaseIterable {
    case firstQuarter = "FIRST_QUARTER"
    case secondQuarter = "SECOND_QUARTER"
    case thirdQuarter = "THIRD_QUARTER"
    case fourthQuarter = "FOURTH_QUARTER"
    case exam = "EXAM"
    case year = "YEAR"
}

public enum Behaviour: String, Codable, Sendable {
    case exemplary = "EXEMPLARY"
    case satisfactory = "SATISFACTORY"
    case unsatisfactory = "UNSATISFACTORY"
    case unknown

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Behaviour(rawValue: raw) ?? .unknown
    }
}
