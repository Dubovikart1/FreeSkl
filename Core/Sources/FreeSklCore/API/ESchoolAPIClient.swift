import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public actor ESchoolAPIClient {
    private static let userAgent = "FreeSkl/1.0"
    private let baseURL: URL
    private let transport: HTTPTransport
    private let tokenStore: TokenStore
    private let now: @Sendable () -> Date
    private var session: AuthSession?

    public init(
        baseURL: URL,
        transport: HTTPTransport,
        tokenStore: TokenStore,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.baseURL = baseURL
        self.transport = transport
        self.tokenStore = tokenStore
        self.now = now
        self.session = try? tokenStore.load()
    }

    public var currentSession: AuthSession? {
        session
    }

    public func loginParent(login: String, password: String) async throws -> AuthSession {
        var request = URLRequest(url: baseURL.appendingPathComponent("auth/login/parent"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        Self.setDefaultHeaders(on: &request)
        request.httpBody = try JSONEncoder().encode(["login": login, "password": password])

        let (data, response) = try await transport.send(request)
        guard (200..<300).contains(response.statusCode) else {
            throw ESchoolAPIError.badResponse(response.statusCode)
        }

        let dto = try makeDecoder().decode(LoginResponseDTO.self, from: data)
        let newSession = AuthSession(
            authToken: dto.authToken.trimmingCharacters(in: .whitespacesAndNewlines),
            refreshToken: dto.refreshToken.trimmingCharacters(in: .whitespacesAndNewlines),
            issuedAt: now()
        )
        try tokenStore.save(newSession)
        session = newSession
        return newSession
    }

    public func refreshIfNeeded() async throws {
        guard let current = try loadedSession() else { return }
        if now().timeIntervalSince(current.issuedAt) > 3_300 {
            _ = try await refresh()
        }
    }

    public func authorized<T: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil
    ) async throws -> T {
        try await authorized(path, method: method, query: query, body: body, retried: false)
    }

    private func authorized<T: Decodable>(
        _ path: String,
        method: String,
        query: [URLQueryItem],
        body: Data?,
        retried: Bool
    ) async throws -> T {
        var request = try makeRequest(path: path, method: method, query: query, body: body)
        if let current = try loadedSession() {
            let token = current.authToken.trimmingCharacters(in: .whitespacesAndNewlines)
            request.setValue(token, forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await transport.send(request)
        if response.statusCode == 401 {
            guard !retried else { throw ESchoolAPIError.unauthorized }
            _ = try await refresh()
            return try await authorized(path, method: method, query: query, body: body, retried: true)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw ESchoolAPIError.badResponse(response.statusCode)
        }
        return try makeDecoder().decode(T.self, from: data)
    }

    private func loadedSession() throws -> AuthSession? {
        if let session { return session }
        let loaded = try tokenStore.load()
        session = loaded
        return loaded
    }

    private func refresh() async throws -> AuthSession {
        guard let current = try loadedSession() else {
            throw ESchoolAPIError.unauthorized
        }

        var request = URLRequest(url: baseURL.appendingPathComponent("auth/refresh"))
        request.httpMethod = "PUT"
        request.setValue("text/plain", forHTTPHeaderField: "Content-Type")
        Self.setDefaultHeaders(on: &request)
        request.httpBody = Data(current.refreshToken.utf8)

        let (data, response) = try await transport.send(request)
        if response.statusCode == 401 {
            throw ESchoolAPIError.unauthorized
        }
        guard (200..<300).contains(response.statusCode) else {
            throw ESchoolAPIError.badResponse(response.statusCode)
        }

        let dto = try makeDecoder().decode(LoginResponseDTO.self, from: data)
        let newSession = AuthSession(
            authToken: dto.authToken.trimmingCharacters(in: .whitespacesAndNewlines),
            refreshToken: dto.refreshToken.trimmingCharacters(in: .whitespacesAndNewlines),
            issuedAt: now()
        )
        try tokenStore.save(newSession)
        session = newSession
        return newSession
    }

    private func makeRequest(
        path: String,
        method: String,
        query: [URLQueryItem],
        body: Data?
    ) throws -> URLRequest {
        let normalized = path.hasPrefix("/") ? String(path.dropFirst()) : path
        var url = baseURL.appendingPathComponent(normalized)
        if !query.isEmpty {
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.queryItems = query
            if let built = components?.url { url = built }
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        Self.setDefaultHeaders(on: &request)
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private static func setDefaultHeaders(on request: inout URLRequest) {
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
    }
}
