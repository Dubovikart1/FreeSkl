import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ESchoolAPIError: Error, Equatable, Sendable {
    case unauthorized
    case badResponse(Int)
    case invalidResponse
}

public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw ESchoolAPIError.invalidResponse
        }
        return (data, http)
    }
}
