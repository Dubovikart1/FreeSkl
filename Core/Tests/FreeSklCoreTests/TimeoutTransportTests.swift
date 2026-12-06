import Foundation
import Testing
@testable import FreeSklCore

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private struct HangingTransport: HTTPTransport {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await Task.sleep(for: .seconds(30))
        throw ESchoolAPIError.invalidResponse
    }
}

@Test func timeoutTransportStopsHangingRequest() async {
    let transport = TimeoutTransport(
        base: HangingTransport(),
        timeout: .milliseconds(50)
    )
    let request = URLRequest(url: URL(string: "https://example.com")!)

    await #expect(throws: ESchoolAPIError.timedOut) {
        try await transport.send(request)
    }
}
