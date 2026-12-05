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

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DecodingKeys.self)
        number = try? container.decode(Int.self, forKey: .number)
        startTime = try? container.decode(String.self, forKey: .startTime)
        subjectId = decodeFlexibleString(from: container, forKey: .subjectId)
        subjectTitle = (try? container.decode(String.self, forKey: .subjectTitle))
            ?? (try? container.decode(String.self, forKey: .sectionTitle))
        teacherName = try? container.decode(String.self, forKey: .teacherName)
        roomId = decodeFlexibleString(from: container, forKey: .roomId)
        homework = try? container.decode(String.self, forKey: .homework)
        topic = try? container.decode(String.self, forKey: .topic)
        lessonMark = try? container.decode(LessonMarkDTO.self, forKey: .lessonMark)
    }

    private enum CodingKeys: String, CodingKey {
        case number, startTime, subjectId, subjectTitle, teacherName, roomId, homework, topic, lessonMark
    }

    private enum DecodingKeys: String, CodingKey {
        case number, startTime, subjectId, subjectTitle, sectionTitle, teacherName, roomId, homework, topic, lessonMark
    }
}

public struct DiaryDayDTO: Codable, Sendable {
    public let dayOfWeek: Int?
    public let date: String?
    public let slots: [LessonSlotDTO]

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        dayOfWeek = try? container.decode(Int.self, forKey: .dayOfWeek)
        date = decodeFlexibleString(from: container, forKey: .date)
        slots = (try? container.decode([LessonSlotDTO].self, forKey: .slots)) ?? []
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

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = decodeFlexibleString(from: container, forKey: .id)
        uuid = decodeFlexibleString(from: container, forKey: .uuid)
        subjectTitle = decodeFlexibleString(from: container, forKey: .subjectTitle)
            ?? decodeFlexibleString(from: container, forKey: .title)
            ?? decodeFlexibleString(from: container, forKey: .name)
            ?? decodeFlexibleString(from: container, forKey: .subject)
            ?? decodeFlexibleString(from: container, forKey: .subjectName)
            ?? decodeFlexibleString(from: container, forKey: .sectionTitle)
        teacher = decodeFlexibleString(from: container, forKey: .teacher)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(uuid, forKey: .uuid)
        try container.encodeIfPresent(subjectTitle, forKey: .subjectTitle)
        try container.encodeIfPresent(teacher, forKey: .teacher)
    }

    private enum CodingKeys: String, CodingKey {
        case id, uuid, subjectTitle, title, name, subject, subjectName, sectionTitle, teacher
    }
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

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try? container.decode(String.self, forKey: .type)
        title = try? container.decode(String.self, forKey: .title)
        startDate = decodeFlexibleString(from: container, forKey: .startDate)
        endDate = decodeFlexibleString(from: container, forKey: .endDate)
    }

    private enum CodingKeys: String, CodingKey {
        case type, title, startDate, endDate
    }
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
        startTs = decodeFlexibleString(from: container, forKey: .startTs)
        endTs = decodeFlexibleString(from: container, forKey: .endTs)
    }

    private enum CodingKeys: String, CodingKey {
        case uuid, summary, startTs, endTs
    }
}

public struct ClassDTO: Codable, Sendable {
    public let uuid: String
    public let name: String?

    public init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if let value = try? container.decode(String.self) {
                uuid = value
                name = nil
                return
            }
            if let value = try? container.decode(Int64.self) {
                uuid = String(value)
                name = nil
                return
            }
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        uuid = decodeFlexibleString(from: container, forKey: .uuid) ?? ""
        name = try? container.decode(String.self, forKey: .name)
    }

    private enum CodingKeys: String, CodingKey {
        case uuid, name
    }
}

public struct ClassesResponseDTO: Codable, Sendable {
    public let classes: [ClassDTO]?
    public let classesByDate: [String: [ClassDTO]]?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        classes = try? container.decode([ClassDTO].self, forKey: .classes)
        classesByDate = (try? container.decode(
            [String: ClassListDTO].self,
            forKey: .classesByDate
        ))?.mapValues(\.values)
    }

    private enum CodingKeys: String, CodingKey {
        case classes, classesByDate
    }
}

private struct ClassListDTO: Codable, Sendable {
    let values: [ClassDTO]

    init(from decoder: Decoder) throws {
        if var container = try? decoder.unkeyedContainer() {
            var decoded: [ClassDTO] = []
            while !container.isAtEnd {
                decoded.append(try container.decode(ClassDTO.self))
            }
            values = decoded
        } else {
            values = [try ClassDTO(from: decoder)]
        }
    }
}

func decodeFlexibleString<K: CodingKey>(
    from container: KeyedDecodingContainer<K>,
    forKey key: K
) -> String? {
    if let value = try? container.decode(String.self, forKey: key) {
        return value
    }
    if let value = try? container.decode(Int64.self, forKey: key) {
        return String(value)
    }
    if let value = try? container.decode(Double.self, forKey: key) {
        return String(value)
    }
    return nil
}

public func makeDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}
