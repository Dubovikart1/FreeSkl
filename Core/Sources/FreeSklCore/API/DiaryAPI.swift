import Foundation

public struct ChildDTO: Codable, Sendable {
    public let profileId: String?
    public let name: String?
}

public struct PersonDTO: Codable, Sendable {
    public let profileId: String?
    public let role: String?
    public let studentsForParent: [ChildDTO]?
}

public struct MeDTO: Codable, Sendable {
    public let schoolId: String?
    public let person: PersonDTO?
}

public enum ChildSelection {
    public static func resolve(children: [ChildDTO], activeId: String?) -> ChildDTO? {
        if let activeId, let match = children.first(where: { $0.profileId == activeId }) {
            return match
        }
        return children.first
    }
}

extension ESchoolAPIClient {
    public func me() async throws -> MeDTO {
        try await authorized("admin/auth/me")
    }

    public func schoolYear() async throws -> SchoolYearDTO {
        try await authorized("education/diary/school_year")
    }

    public func timeActivities() async throws -> [TimeActivityDTO] {
        try await authorized("education/diary/time_activities")
    }

    public func weekActivities() async throws -> [WeekActivityDTO] {
        try await authorized("education/diary/time_activities/week_activities")
    }

    public func classes(
        school: String,
        student: String,
        from: String,
        to: String
    ) async throws -> ClassesResponseDTO {
        let body = try JSONEncoder().encode(["from": from, "to": to])
        return try await authorized(
            "education/diary/schools/\(school)/students/\(student)/classes",
            method: "POST",
            body: body
        )
    }

    public func lessons(
        school: String,
        class: String,
        student: String,
        week: String
    ) async throws -> [DiaryDayDTO] {
        let classId = `class`
        let path = "education/diary/schools/\(school)/classes/\(classId)/students/\(student)/lessons"
        return try await authorized(
            path,
            query: [URLQueryItem(name: "week_activity_uuid", value: week)]
        )
    }

    public func subjects(
        school: String,
        class: String,
        student: String
    ) async throws -> [SubjectDTO] {
        let classId = `class`
        let path = "education/diary/schools/\(school)/classes/\(classId)/students/\(student)/educational_subjects"
        return try await authorized(path)
    }

    public func finalMarks(
        school: String,
        class: String,
        student: String
    ) async throws -> FinalMarksDTO {
        let classId = `class`
        let path = "education/diary/schools/\(school)/classes/\(classId)/students/\(student)/final/whole"
        return try await authorized(path)
    }
}
