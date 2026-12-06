import Foundation
import SwiftUI
import WebKit
import FreeSklCore

private let sessionMessageName = "freesklSession"

struct WebLoginView: UIViewRepresentable {
    let onSuccess: (AuthSession) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSuccess: onSuccess)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()

        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: sessionMessageName)
        let watcherSource = """
        (function() {
            if (window.__freesklSessionWatcher) { return; }
            window.__freesklSessionWatcher = setInterval(function() {
                try {
                    var raw = window.localStorage.getItem('e-school-auth-diary');
                    if (raw && raw !== 'null') {
                        window.webkit.messageHandlers.\(sessionMessageName).postMessage(raw);
                    }
                } catch (error) {}
            }, 500);
        })();
        """
        contentController.addUserScript(
            WKUserScript(source: watcherSource, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        configuration.userContentController = contentController

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        webView.load(URLRequest(url: URL(string: "https://diary.e-schools.by/")!))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: sessionMessageName)
        webView.stopLoading()
        webView.navigationDelegate = nil
        coordinator.webView = nil
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private let onSuccess: (AuthSession) -> Void
        weak var webView: WKWebView?
        private var didSucceed = false

        init(onSuccess: @escaping (AuthSession) -> Void) {
            self.onSuccess = onSuccess
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
            guard !didSucceed else { return }

            webView.evaluateJavaScript("window.localStorage.getItem('e-school-auth-diary')") { [weak self] result, _ in
                guard let raw = result as? String, raw != "null" else { return }
                Task { @MainActor [weak self] in
                    self?.handleSessionJSON(raw)
                }
            }
        }

        nonisolated func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            MainActor.assumeIsolated {
                guard message.name == sessionMessageName,
                      let raw = message.body as? String else {
                    return
                }
                handleSessionJSON(raw)
            }
        }

        private func handleSessionJSON(_ raw: String) {
            guard !didSucceed,
                  let data = raw.data(using: .utf8),
                  let session = Self.parseSession(from: data) else {
                return
            }

            didSucceed = true
            stopWatcher()

            let activeChildId = Self.activeChildProfileId(from: data)
            if let activeChildId {
                UserDefaults.standard.set(activeChildId, forKey: ActiveChildStorage.defaultsKey)
            }

            guard let webView else {
                onSuccess(session)
                return
            }

            webView.configuration.websiteDataStore.httpCookieStore.getAllCookies { [weak self] cookies in
                cookies.forEach { HTTPCookieStorage.shared.setCookie($0) }
                Task { @MainActor [weak self] in
                    self?.onSuccess(session)
                }
            }
        }

        private func stopWatcher() {
            webView?.evaluateJavaScript(
                "if (window.__freesklSessionWatcher) { clearInterval(window.__freesklSessionWatcher); window.__freesklSessionWatcher = null; }"
            )
        }

        private static func parseSession(from data: Data) -> AuthSession? {
            struct StoredSession: Decodable {
                let authToken: String
                let refreshToken: String
                let issuedAt: Double
            }

            guard let stored = try? JSONDecoder().decode(StoredSession.self, from: data) else {
                return nil
            }
            let authToken = stored.authToken.trimmingCharacters(in: .whitespacesAndNewlines)
            let refreshToken = stored.refreshToken.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !authToken.isEmpty, !refreshToken.isEmpty else {
                return nil
            }

            let seconds = stored.issuedAt < 10_000_000_000
                ? stored.issuedAt
                : stored.issuedAt / 1000

            return AuthSession(
                authToken: authToken,
                refreshToken: refreshToken,
                issuedAt: Date(timeIntervalSince1970: seconds)
            )
        }

        private static func activeChildProfileId(from data: Data) -> String? {
            guard let object = try? JSONSerialization.jsonObject(with: data),
                  let root = object as? [String: Any] else {
                return nil
            }

            let activeChild = root["activeChild"]
            if let string = activeChild as? String {
                return normalizedId(string)
            }
            if let dictionary = root["activeChild"] as? [String: Any] {
                for key in ["profile_id", "profileId", "id"] {
                    if let value = dictionary[key] {
                        if let id = normalizedId(value) { return id }
                    }
                }
            }
            if let person = root["person"] as? [String: Any],
               let activeChild = person["activeChild"] {
                if let string = activeChild as? String {
                    return normalizedId(string)
                }
                if let dictionary = activeChild as? [String: Any] {
                    for key in ["profile_id", "profileId", "id"] {
                        if let value = dictionary[key] {
                            if let id = normalizedId(value) { return id }
                        }
                    }
                }
            }
            return nil
        }

        private static func normalizedId(_ value: Any) -> String? {
            let raw: String?
            if let string = value as? String {
                raw = string
            } else if let number = value as? NSNumber {
                raw = number.stringValue
            } else {
                raw = nil
            }
            let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }
    }
}
