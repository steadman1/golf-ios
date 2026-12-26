import Foundation
import GolfCore

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Sends requests to a GolfBot server. Features depend on this and not on the network.
public protocol APIClient: Sendable {
    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response
}

/// One HTTP exchange. Tests answer from a script; the app uses ``URLSessionTransport``.
public protocol HTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// The app's client.
///
/// A server that restarted has forgotten the session, and answers 401. The session is then
/// opened again (the cookie keeps the same player) and the request made once more: a 401
/// means nothing was done. Every other failure is reported and never repeated here, because
/// a move whose answer was lost may well have been played.
public struct LiveAPIClient: APIClient {
    private let environment: APIEnvironment
    private let transport: any HTTPTransport

    public init(environment: APIEnvironment, transport: any HTTPTransport) {
        self.environment = environment
        self.transport = transport
    }

    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        do {
            return try await attempt(endpoint)
        } catch APIError.http(status: 401, _) {
            _ = try await attempt(Endpoint<Session>.session)
            return try await attempt(endpoint)
        }
    }

    private func attempt<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        var request = URLRequest(url: try environment.url(endpoint.path))
        request.httpMethod = endpoint.method
        if let body = endpoint.body {
            request.httpBody = try JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await exchange(request)
        switch response.statusCode {
        case 200..<300:
            do {
                return try JSONDecoder().decode(Response.self, from: data)
            } catch {
                throw APIError.unreadable
            }
        case 300..<400:
            throw APIError.redirected
        default:
            throw APIError.http(status: response.statusCode, detail: Refusal.detail(in: data))
        }
    }

    private func exchange(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            return try await transport.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as URLError {
            throw APIError.unreachable(error.code)
        }
    }
}

/// The body of a refusal. `detail` is a sentence for the player, except when a field was
/// the wrong shape: then it is a list, and the web shows a sentence of its own.
private struct Refusal: Decodable {
    let detail: String

    /// web: `api()`, app.js:525-534
    static func detail(in data: Data) -> String {
        if let refusal = try? JSONDecoder().decode(Refusal.self, from: data) {
            return refusal.detail
        }
        let isJSON = (try? JSONDecoder().decode(JSONValue.self, from: data)) != nil
        return isJSON
            ? "Check the form fields and try again."
            : "The server could not complete the request."
    }
}
