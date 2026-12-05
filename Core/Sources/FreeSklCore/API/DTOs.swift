import Foundation

public struct LessonMarkDTO: Decodable, Sendable {
    public let mark: String?
    public let kind: MarkKind?
    public let comment: String?
}

public struct LessonSlotDTO: Decodable, Sendable {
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

public struct DiaryDayDTO: Decodable, Sendable {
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

public struct SubjectDTO: Decodable, Sendable {
    public let id: String?
    public let uuid: String?
    public let subjectTitle: String?
    public let teacher: String?
}

public struct FinalMarkDTO: Decodable, Sendable {
    public let mark: String?
    public let kind: MarkKind?
}

public struct FinalMarksDTO: Decodable, Sendable {
    public let marks: [String: [String: FinalMarkDTO]]?
}

public struct SchoolYearDTO: Decodable, Sendable {
    public let year: String?
}

public struct TimeActivityDTO: Decodable, Sendable {
    public let type: String?
    public let title: String?
    public let startDate: String?
    public let endDate: String?
}

public struct WeekActivityDTO: Decodable, Sendable {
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

public struct ClassDTO: Decodable, Sendable {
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

public struct ClassesResponseDTO: Decodable, Sendable {
    public let classes: [ClassDTO]?
    public let classesByDate: [String: [ClassDTO]]?
}

public func makeDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}
