import Foundation
import Testing
@testable import FreeSklCore

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private let baseURL = URL(string: "https://diary.e-schools.by/api/v1")!

private final class MockTransport: HTTPTransport, @unchecked Sendable {
    var requests: [URLRequest] = []
    var responses: [(Data, Int)] = []

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let (data, code) = responses.removeFirst()
        return (data, HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
    }
}

private final class MemoryStore: TokenStore, @unchecked Sendable {
    var session: AuthSession?
    func load() throws -> AuthSession? { session }
    func save(_ s: AuthSession) throws { session = s }
    func clear() throws { session = nil }
}

private struct Payload: Decodable, Equatable {
    let value: Int
}

private func session(
    auth: String = "AUTH",
    refresh: String = "REFRESH",
    issuedAt: Date = Date(timeIntervalSince1970: 1_000)
) -> AuthSession {
    AuthSession(authToken: auth, refreshToken: refresh, issuedAt: issuedAt)
}

private func loginJSON(_ auth: String = "A2", _ refresh: String = "R2") -> Data {
    Data(#"{"auth_token":"\#(auth)","refresh_token":"\#(refresh)"}"#.utf8)
}

@Test func loginParentSendsPostJSONAndSavesSession() async throws {
    let transport = MockTransport()
    transport.responses = [(loginJSON("NEW_AUTH", "NEW_REFRESH"), 200)]
    let store = MemoryStore()
    let fixed = Date(timeIntervalSince1970: 5_000)
    let client = ESchoolAPIClient(
        baseURL: baseURL,
        transport: transport,
        tokenStore: store,
        now: { fixed }
    )

    let result = try await client.loginParent(login: "user", password: "secret")

    let expected = session(auth: "NEW_AUTH", refresh: "NEW_REFRESH", issuedAt: fixed)
    #expect(result == expected)
    #expect(store.session == expected)
    #expect(await client.currentSession == expected)

    #expect(transport.requests.count == 1)
    let request = transport.requests[0]
    #expect(request.httpMethod == "POST")
    #expect(request.url?.path == "/api/v1/auth/login/parent")
    #expect(request.value(forHTTPHeaderField: "User-Agent") == "FreeSkl/1.0")
    #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    let body = try #require(request.httpBody)
    let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
    #expect(json["login"] == "user")
    #expect(json["password"] == "secret")
}

@Test func authorizedSendsRawAuthorizationHeader() async throws {
    let transport = MockTransport()
    transport.responses = [(Data(#"{"value":42}"#.utf8), 200)]
    let store = MemoryStore()
    store.session = session(auth: "RAW_TOKEN")
    let client = ESchoolAPIClient(baseURL: baseURL, transport: transport, tokenStore: store)

    let payload: Payload = try await client.authorized("education/diary/school_year")

    #expect(payload == Payload(value: 42))
    let request = try #require(transport.requests.first)
    #expect(request.value(forHTTPHeaderField: "Authorization") == "RAW_TOKEN")
    #expect(request.value(forHTTPHeaderField: "User-Agent") == "FreeSkl/1.0")
    #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    #expect(request.url?.path == "/api/v1/education/diary/school_year")
}

@Test func authorizedOn401RefreshesOnceAndRetries() async throws {
    let transport = MockTransport()
    transport.responses = [
        (Data(), 401),
        (loginJSON("A2", "R2"), 200),
        (Data(#"{"value":7}"#.utf8), 200),
    ]
    let store = MemoryStore()
    store.session = session(auth: "OLD", refresh: "OLD_REFRESH")
    let client = ESchoolAPIClient(baseURL: baseURL, transport: transport, tokenStore: store)

    let payload: Payload = try await client.authorized("education/diary/time_activities")

    #expect(payload == Payload(value: 7))
    #expect(transport.requests.count == 3)

    let refreshRequest = transport.requests[1]
    #expect(refreshRequest.httpMethod == "PUT")
    #expect(refreshRequest.url?.path == "/api/v1/auth/refresh")
    #expect(refreshRequest.value(forHTTPHeaderField: "Content-Type") == "text/plain")
    #expect(refreshRequest.value(forHTTPHeaderField: "User-Agent") == "FreeSkl/1.0")
    #expect(refreshRequest.httpBody == Data("OLD_REFRESH".utf8))

    let retryRequest = transport.requests[2]
    #expect(retryRequest.value(forHTTPHeaderField: "Authorization") == "A2")
    #expect(store.session?.authToken == "A2")
    #expect(store.session?.refreshToken == "R2")
}

@Test func authorizedThrowsUnauthorizedAfterSecond401() async throws {
    let transport = MockTransport()
    transport.responses = [
        (Data(), 401),
        (loginJSON("A2", "R2"), 200),
        (Data(), 401),
    ]
    let store = MemoryStore()
    store.session = session()
    let client = ESchoolAPIClient(baseURL: baseURL, transport: transport, tokenStore: store)

    await #expect(throws: ESchoolAPIError.unauthorized) {
        let _: Payload = try await client.authorized("education/diary/school_year")
    }
    #expect(transport.requests.count == 3)
}

@Test func refreshIfNeededRefreshesWhenStale() async throws {
    let transport = MockTransport()
    transport.responses = [(loginJSON("A3", "R3"), 200)]
    let store = MemoryStore()
    let issuedAt = Date(timeIntervalSince1970: 10_000)
    store.session = session(auth: "A", refresh: "R", issuedAt: issuedAt)
    let client = ESchoolAPIClient(
        baseURL: baseURL,
        transport: transport,
        tokenStore: store,
        now: { issuedAt.addingTimeInterval(3_301) }
    )

    try await client.refreshIfNeeded()

    #expect(transport.requests.count == 1)
    let request = transport.requests[0]
    #expect(request.httpMethod == "PUT")
    #expect(request.url?.path == "/api/v1/auth/refresh")
    #expect(request.value(forHTTPHeaderField: "Content-Type") == "text/plain")
    #expect(request.httpBody == Data("R".utf8))
    #expect(store.session?.authToken == "A3")
    #expect(store.session?.refreshToken == "R3")
}

@Test func refreshIfNeededDoesNotTouchNetworkWhenFresh() async throws {
    let transport = MockTransport()
    let store = MemoryStore()
    let issuedAt = Date(timeIntervalSince1970: 10_000)
    store.session = session(issuedAt: issuedAt)
    let client = ESchoolAPIClient(
        baseURL: baseURL,
        transport: transport,
        tokenStore: store,
        now: { issuedAt.addingTimeInterval(3_300) }
    )

    try await client.refreshIfNeeded()

    #expect(transport.requests.isEmpty)
    #expect(store.session?.authToken == "AUTH")
}
