import Foundation
import SwiftUI
import WebKit
import FreeSklCore

struct WebLoginView: UIViewRepresentable {
    let onSuccess: (AuthSession) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSuccess: onSuccess)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.load(URLRequest(url: URL(string: "https://diary.e-schools.by/")!))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let onSuccess: (AuthSession) -> Void
        private var didSucceed = false

        init(onSuccess: @escaping (AuthSession) -> Void) {
            self.onSuccess = onSuccess
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
            guard !didSucceed else { return }

            webView.evaluateJavaScript("window.localStorage.getItem('e-school-auth-diary')") { [weak self, weak webView] result, _ in
                guard let self, let webView, !self.didSucceed else { return }
                guard let json = result as? String,
                      json != "null",
                      let data = json.data(using: .utf8),
                      let session = Self.parseSession(from: data) else {
                    return
                }

                self.didSucceed = true

                webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { [self] cookies in
                    cookies.forEach { HTTPCookieStorage.shared.setCookie($0) }
                    Task { @MainActor in
                        self.onSuccess(session)
                    }
                }
            }
        }

        private static func parseSession(from data: Data) -> AuthSession? {
            struct StoredSession: Decodable {
                let authToken: String
                let refreshToken: String
                let issuedAt: Double
            }

            guard let stored = try? JSONDecoder().decode(StoredSession.self, from: data),
                  !stored.authToken.isEmpty,
                  !stored.refreshToken.isEmpty else {
                return nil
            }

            let seconds = stored.issuedAt < 10_000_000_000
                ? stored.issuedAt
                : stored.issuedAt / 1000

            return AuthSession(
                authToken: stored.authToken,
                refreshToken: stored.refreshToken,
                issuedAt: Date(timeIntervalSince1970: seconds)
            )
        }
    }
}
