import Foundation

public struct AuthSession: Codable, Sendable, Equatable {
    public var authToken: String
    public var refreshToken: String
    public var issuedAt: Date

    public init(authToken: String, refreshToken: String, issuedAt: Date) {
        self.authToken = authToken
        self.refreshToken = refreshToken
        self.issuedAt = issuedAt
    }
}

public protocol TokenStore: Sendable {
    func load() throws -> AuthSession?
    func save(_ session: AuthSession) throws
    func clear() throws
}

public struct LoginResponseDTO: Decodable, Sendable {
    public let authToken: String
    public let refreshToken: String
}
