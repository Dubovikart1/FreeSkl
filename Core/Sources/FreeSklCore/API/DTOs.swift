import Foundation

public struct LessonMarkDTO: Codable, Sendable {
    public let mark: String?
    public let kind: MarkKind?
    public let comment: String?
}

public struct LessonSlotDTO: Codable, Sendable {
    public let number: Int?
    public let startTime: String?
    public let subjectId: String?
    public let subjectTitle: String?
    public let teacherName: String?
    public let roomId: String?
    public let homework: String?
    public let topic: String?
    public let lessonMark: LessonMarkDTO?
}

public struct DiaryDayDTO: Codable, Sendable {
    public let dayOfWeek: Int?
    public let date: String?
    public let slots: [LessonSlotDTO]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dayOfWeek = try container.decodeIfPresent(Int.self, forKey: .dayOfWeek)
        date = try container.decodeIfPresent(String.self, forKey: .date)
        slots = try container.decodeIfPresent([LessonSlotDTO].self, forKey: .slots) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case dayOfWeek, date, slots
    }
}

public struct SubjectDTO: Codable, Sendable {
    public let id: String?
    public let uuid: String?
    public let subjectTitle: String?
    public let teacher: String?
}

public struct FinalMarkDTO: Codable, Sendable {
    public let mark: String?
    public let kind: MarkKind?
}

public struct FinalMarksDTO: Codable, Sendable {
    public let marks: [String: [String: FinalMarkDTO]]?
}

public struct SchoolYearDTO: Codable, Sendable {
    public let year: String?
}

public struct TimeActivityDTO: Codable, Sendable {
    public let type: String?
    public let title: String?
    public let startDate: String?
    public let endDate: String?
}

public struct WeekActivityDTO: Codable, Sendable {
    public let uuid: String
    public let summary: String?
    public let startTs: String?
    public let endTs: String?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        uuid = try container.decodeIfPresent(String.self, forKey: .uuid) ?? ""
        summary = try container.decodeIfPresent(String.self, forKey: .summary)
        startTs = try container.decodeIfPresent(String.self, forKey: .startTs)
        endTs = try container.decodeIfPresent(String.self, forKey: .endTs)
    }

    private enum CodingKeys: String, CodingKey {
        case uuid, summary, startTs, endTs
    }
}

public struct ClassDTO: Codable, Sendable {
    public let uuid: String
    public let name: String?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        uuid = try container.decodeIfPresent(String.self, forKey: .uuid) ?? ""
        name = try container.decodeIfPresent(String.self, forKey: .name)
    }

    private enum CodingKeys: String, CodingKey {
        case uuid, name
    }
}

public struct ClassesResponseDTO: Codable, Sendable {
    public let classes: [ClassDTO]?
    public let classesByDate: [String: [ClassDTO]]?
}

public func makeDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}
