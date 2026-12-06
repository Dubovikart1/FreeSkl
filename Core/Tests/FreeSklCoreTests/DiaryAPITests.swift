import Foundation
import Testing
@testable import FreeSklCore

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let diaryBaseURL = URL(string: "https://diary.e-schools.by/api/v1")!

private final class DiaryMockTransport: HTTPTransport, @unchecked Sendable {
    var requests: [URLRequest] = []
    var responses: [(Data, Int)] = []

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let (data, code) = responses.removeFirst()
        return (data, HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
    }
}

private final class DiaryMemoryStore: TokenStore, @unchecked Sendable {
    var session: AuthSession?
    func load() throws -> AuthSession? { session }
    func save(_ s: AuthSession) throws { session = s }
    func clear() throws { session = nil }
}

private func makeClient(_ transport: DiaryMockTransport) -> ESchoolAPIClient {
    let store = DiaryMemoryStore()
    store.session = AuthSession(authToken: "AUTH", refreshToken: "REFRESH", issuedAt: Date(timeIntervalSince1970: 1_000))
    return ESchoolAPIClient(baseURL: diaryBaseURL, transport: transport, tokenStore: store)
}

private func json(_ raw: String) -> Data { Data(raw.utf8) }

private func queryValue(_ request: URLRequest, _ name: String) -> String? {
    URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?
        .queryItems?
        .first { $0.name == name }?
        .value
}

@Test func meDecodesAndUsesAdminAuthPath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json(#"{"school_id":"s1","person":{"profile_id":"p1"}}"#), 200)]
    let client = makeClient(transport)

    let me = try await client.me()

    #expect(me.schoolId == "s1")
    #expect(me.person?.profileId == "p1")

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/admin/auth/me")
}

@Test func timeActivitiesUsesDiaryPath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json("[]"), 200)]
    let client = makeClient(transport)

    let activities = try await client.timeActivities()

    #expect(activities.isEmpty)
    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/education/diary/time_activities")
}

@Test func weekActivitiesUsesNestedPath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json("[]"), 200)]
    let client = makeClient(transport)

    _ = try await client.weekActivities()

    let request = try #require(transport.requests.first)
    #expect(request.url?.path == "/api/v1/education/diary/time_activities/week_activities")
}

@Test func schoolYearUsesDiaryPath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json(#"{"year":"2024/2025"}"#), 200)]
    let client = makeClient(transport)

    let year = try await client.schoolYear()

    #expect(year.year == "2024/2025")
    let request = try #require(transport.requests.first)
    #expect(request.url?.path == "/api/v1/education/diary/school_year")
}

@Test func lessonsSendsWeekActivityUUIDQuery() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json("[]"), 200)]
    let client = makeClient(transport)

    _ = try await client.lessons(school: "s1", class: "c1", student: "st1", week: "w1")

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/education/diary/schools/s1/classes/c1/students/st1/lessons")
    #expect(queryValue(request, "week_activity_uuid") == "w1")
}

@Test func classesPostsFromToJSONBody() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json(#"{"classes":[]}"#), 200)]
    let client = makeClient(transport)

    _ = try await client.classes(school: "s1", student: "st1", from: "2024-01-01", to: "2024-01-07")

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/api/v1/education/diary/schools/s1/students/st1/classes")
    let body = try #require(request.httpBody)
    let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
    #expect(object["from"] == "2024-01-01")
    #expect(object["to"] == "2024-01-07")
}

@Test func subjectsUsesEducationalSubjectsPath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json("[]"), 200)]
    let client = makeClient(transport)

    _ = try await client.subjects(school: "s1", class: "c1", student: "st1")

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/education/diary/schools/s1/classes/c1/students/st1/educational_subjects")
}

@Test func finalMarksUsesFinalWholePath() async throws {
    let transport = DiaryMockTransport()
    transport.responses = [(json(#"{"marks":{}}"#), 200)]
    let client = makeClient(transport)

    _ = try await client.finalMarks(school: "s1", class: "c1", student: "st1")

    let request = try #require(transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.url?.path == "/api/v1/education/diary/schools/s1/classes/c1/students/st1/final/whole")
}

@Test func childSelectionPrefersMatchingActiveId() {
    let children = [
        ChildDTO(profileId: "a", name: "Аня"),
        ChildDTO(profileId: "b", name: "Боря"),
    ]
    #expect(ChildSelection.resolve(children: children, activeId: "b")?.profileId == "b")
}

@Test func childSelectionFallsBackToFirstWhenActiveIdMissing() {
    let children = [
        ChildDTO(profileId: "a", name: "Аня"),
        ChildDTO(profileId: "b", name: "Боря"),
    ]
    #expect(ChildSelection.resolve(children: children, activeId: "zzz")?.profileId == "a")
    #expect(ChildSelection.resolve(children: children, activeId: nil)?.profileId == "a")
}

@Test func childSelectionReturnsNilWhenEmpty() {
    #expect(ChildSelection.resolve(children: [], activeId: "a") == nil)
}
