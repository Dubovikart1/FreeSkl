import Foundation

public struct ChildDTO: Codable, Sendable {
    public let profileId: String?
    public let name: String?
    public let schoolId: String?
    public let classUuid: String?

    public init(
        profileId: String?,
        name: String?,
        schoolId: String? = nil,
        classUuid: String? = nil
    ) {
        self.profileId = profileId
        self.name = name
        self.schoolId = schoolId
        self.classUuid = classUuid
    }

    private enum CodingKeys: String, CodingKey {
        case profileId
        case name
        case schoolId
        case classUuid
    }

    private enum DecodingKeys: String, CodingKey {
        case profileId
        case name
        case fullName
        case schoolId
        case classUuid
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DecodingKeys.self)
        profileId = Self.identifier(in: container, forKey: .profileId)
        schoolId = Self.identifier(in: container, forKey: .schoolId)
        classUuid = Self.identifier(in: container, forKey: .classUuid)
        let shortName = try? container.decode(String.self, forKey: .name)
        let fullName = try? container.decode(String.self, forKey: .fullName)
        name = shortName ?? fullName
    }

    private static func identifier(
        in container: KeyedDecodingContainer<DecodingKeys>,
        forKey key: DecodingKeys
    ) -> String? {
        if let value = try? container.decode(String.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return String(value)
        }
        return nil
    }
}

public struct PersonDTO: Codable, Sendable {
    public let profileId: String?
    public let role: String?
    public let roles: [String]?
    public let personKind: String?
    public let fullName: String?
    public let classUuid: String?
    public let studentsForParent: [ChildDTO]?

    public init(
        profileId: String?,
        role: String?,
        studentsForParent: [ChildDTO]? = nil
    ) {
        self.profileId = profileId
        self.role = role
        self.roles = role.map { [$0] }
        self.personKind = role
        self.fullName = nil
        self.classUuid = nil
        self.studentsForParent = studentsForParent
    }

    private enum CodingKeys: String, CodingKey {
        case profileId
        case role
        case roles
        case personKind
        case fullName
        case classUuid
        case studentsForParent
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profileId = Self.identifier(in: container, forKey: .profileId)
        role = try? container.decode(String.self, forKey: .role)
        roles = Self.stringList(in: container, forKey: .roles)
        personKind = try? container.decode(String.self, forKey: .personKind)
        fullName = try? container.decode(String.self, forKey: .fullName)
        classUuid = Self.identifier(in: container, forKey: .classUuid)
        studentsForParent = try? container.decode([ChildDTO].self, forKey: .studentsForParent)
    }

    private static func identifier(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let value = try? container.decode(String.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return String(value)
        }
        return nil
    }

    private static func stringList(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> [String]? {
        if let list = try? container.decode([String].self, forKey: key) {
            return list
        }
        if let single = try? container.decode(String.self, forKey: key) {
            return [single]
        }
        return nil
    }
}

public struct MeDTO: Codable, Sendable {
    public let schoolId: String?
    public let person: PersonDTO?
    public let profileId: String?
    public let role: String?
    public let roles: [String]?
    public let personKind: String?
    public let fullName: String?
    public let classUuid: String?
    public let studentsForParent: [ChildDTO]?
    public let activeChild: String?

    public init(schoolId: String?, person: PersonDTO?) {
        self.schoolId = schoolId
        self.person = person
        self.profileId = nil
        self.role = nil
        self.roles = nil
        self.personKind = nil
        self.fullName = nil
        self.classUuid = nil
        self.studentsForParent = nil
        self.activeChild = nil
    }

    private enum CodingKeys: String, CodingKey {
        case schoolId
        case person
        case profileId
        case role
        case roles
        case personKind
        case fullName
        case classUuid
        case studentsForParent
        case activeChild
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schoolId = Self.identifier(in: container, forKey: .schoolId)
        if let decoded = try? container.decode(PersonDTO.self, forKey: .person) {
            person = decoded
        } else {
            person = nil
        }
        profileId = Self.identifier(in: container, forKey: .profileId)
        role = try? container.decode(String.self, forKey: .role)
        roles = Self.roles(in: container)
        personKind = try? container.decode(String.self, forKey: .personKind)
        fullName = try? container.decode(String.self, forKey: .fullName)
        classUuid = Self.identifier(in: container, forKey: .classUuid)
        studentsForParent = try? container.decode([ChildDTO].self, forKey: .studentsForParent)
        activeChild = Self.identifier(in: container, forKey: .activeChild)
    }

    public var effectivePersonKind: String? {
        person?.personKind ?? personKind ?? person?.role ?? role
    }

    public var effectiveProfileId: String? {
        person?.profileId ?? profileId
    }

    public var effectiveFullName: String? {
        person?.fullName ?? fullName
    }

    public var effectiveClassUuid: String? {
        person?.classUuid ?? classUuid
    }

    public var effectiveChildren: [ChildDTO] {
        if let nested = person?.studentsForParent, !nested.isEmpty {
            return nested
        }
        return studentsForParent ?? []
    }

    public var effectiveRoles: [String] {
        if let nested = person?.roles, !nested.isEmpty {
            return nested
        }
        if let roles, !roles.isEmpty {
            return roles
        }
        if let role = person?.role ?? role {
            return [role]
        }
        return []
    }

    private static func identifier(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let value = try? container.decode(String.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return String(value)
        }
        return nil
    }

    private static func roles(in container: KeyedDecodingContainer<CodingKeys>) -> [String]? {
        if let list = try? container.decode([String].self, forKey: .roles) {
            return list
        }
        if let single = try? container.decode(String.self, forKey: .roles) {
            return [single]
        }
        if let single = try? container.decode(String.self, forKey: .role) {
            return [single]
        }
        return nil
    }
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
