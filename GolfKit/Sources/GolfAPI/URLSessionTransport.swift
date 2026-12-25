import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Refuses every redirect. The original 3xx answer comes back in its place, so the
/// session cookie never goes anywhere but the server the app was given.
final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// The app's connection to the server: one session, with one cookie store, for requests
/// and sockets alike. The cookies are the player's identity (DESIGN §9.1).
public final class URLSessionTransport: HTTPTransport, TableSocketFactory {
    let session: URLSession

    /// - Parameter configuration: its cookie storage decides who the player is, and
    ///   whether they are still that player at the next launch.
    public init(configuration: URLSessionConfiguration) {
        session = URLSession(
            configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        // Named here too: on Apple platforms a task's own delegate is asked first.
        let (data, response) = try await session.data(for: request, delegate: RedirectGuard())
        guard let http = response as? HTTPURLResponse else { throw APIError.unreadable }
        #if canImport(FoundationNetworking)
            keepCookies(of: http)
        #endif
        return (data, http)
    }

    #if canImport(FoundationNetworking)
        /// Off Apple's platforms Foundation keeps a cookie only when its header is spelled
        /// `Set-Cookie`, and GolfBot's server sends `set-cookie`.
        private func keepCookies(of response: HTTPURLResponse) {
            guard let url = response.url,
                let fields = response.allHeaderFields as? [String: String]
            else { return }
            for cookie in HTTPCookie.cookies(withResponseHeaderFields: fields, for: url) {
                session.configuration.httpCookieStorage?.setCookie(cookie)
            }
        }
    #endif

    public func open(_ url: URL) -> any TableSocket {
        var request = URLRequest(url: url)
        // Written out by hand, so that it does not matter whether the system counts a
        // `ws` address as the same place as the `http` one that set the cookies (A §14.2).
        request.httpShouldHandleCookies = false
        for (field, value) in cookieHeader(for: url) {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return URLSessionTableSocket(task: session.webSocketTask(with: request))
    }

    private func cookieHeader(for socketURL: URL) -> [String: String] {
        guard var address = URLComponents(url: socketURL, resolvingAgainstBaseURL: false) else {
            return [:]
        }
        address.scheme = address.scheme == "ws" ? "http" : "https"
        guard let page = address.url,
            let cookies = session.configuration.httpCookieStorage?.cookies(for: page)
        else { return [:] }
        return HTTPCookie.requestHeaderFields(with: cookies)
    }
}

/// A table's socket over `URLSessionWebSocketTask`.
struct URLSessionTableSocket: TableSocket {
    let task: URLSessionWebSocketTask

    init(task: URLSessionWebSocketTask) {
        self.task = task
        task.resume()
    }

    func send(_ text: String) async throws {
        try await task.send(.string(text))
    }

    func receive() async throws -> Data {
        switch try await task.receive() {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: Data()
        }
    }

    func close() {
        task.cancel(with: .goingAway, reason: nil)
    }
}
