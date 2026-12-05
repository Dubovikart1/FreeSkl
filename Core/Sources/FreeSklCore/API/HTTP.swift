import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum ESchoolAPIError: Error, Equatable, Sendable {
    case unauthorized
    case badResponse(Int)
    case invalidResponse
    case timedOut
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

public struct TimeoutTransport: HTTPTransport {
    private let base: any HTTPTransport
    private let timeout: Duration

    public init(
        base: any HTTPTransport,
        timeout: Duration = .seconds(20)
    ) {
        self.base = base
        self.timeout = timeout
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await withThrowingTaskGroup(
            of: (Data, HTTPURLResponse).self
        ) { group in
            group.addTask {
                try await base.send(request)
            }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw ESchoolAPIError.timedOut
            }
            defer { group.cancelAll() }

            guard let result = try await group.next() else {
                throw ESchoolAPIError.invalidResponse
            }
            return result
        }
    }
}
