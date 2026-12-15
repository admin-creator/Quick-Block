import Foundation

struct LocalizedText: Decodable, Equatable {
    let en: String
    let hi: String
    var current: String { Locale.preferredLanguages.first?.hasPrefix("hi") == true && !hi.isEmpty ? hi : en }
}

struct LocalizedList: Decodable, Equatable {
    let en: [String]
    let hi: [String]
    var current: [String] { Locale.preferredLanguages.first?.hasPrefix("hi") == true && !hi.isEmpty ? hi : en }
}

struct ListPrice: Decodable, Equatable {
    let amountMinor: Int
    let currency: String
    let exponent: Int

    var formatted: String {
        let amount = Decimal(amountMinor) / pow(Decimal(10), exponent)
        return amount.formatted(.currency(code: currency))
    }
}

struct Plan: Decodable, Identifiable, Equatable {
    let id: String
    let name: LocalizedText
    let features: LocalizedList
    let period: String
    let appleProductId: String
    let listPrice: ListPrice
}

enum APIError: Error {
    case notConfigured, unauthorized, badResponse
}

/// The app's only network traffic besides Apple's own StoreKit.
/// No file, scan result or history is ever sent.
struct PlansAPI {
    private struct Session: Decodable { let token: String }
    private struct PlanList: Decodable { let plans: [Plan] }
    private static let account = "app-session"

    var baseURL: URL? = AppConfig.apiBaseURL
    var urlSession: URLSession = URLSession(configuration: .ephemeral)

    func fetchPlans() async throws -> [Plan] {
        do {
            return try await plans(token: try await token())
        } catch APIError.unauthorized {
            Keychain.delete(Self.account)
            return try await plans(token: try await token())
        }
    }

    /// Deletes the anonymous session on the server and from the Keychain.
    func deleteSession() async throws {
        guard let token = Keychain.read(Self.account) else { return }
        do {
            _ = try await send("api/v1/app/sessions/current", method: "DELETE", token: token)
        } catch APIError.unauthorized {
            // Already gone on the server.
        }
        Keychain.delete(Self.account)
    }

    private func token() async throws -> String {
        if let saved = Keychain.read(Self.account) { return saved }
        let data = try await send("api/v1/app/sessions", method: "POST", token: nil)
        let session = try JSONDecoder().decode(Session.self, from: data)
        Keychain.save(session.token, account: Self.account)
        return session.token
    }

    private func plans(token: String) async throws -> [Plan] {
        let data = try await send("api/v1/app/plans", method: "GET", token: token)
        return try JSONDecoder().decode(PlanList.self, from: data).plans
    }

    private func send(_ path: String, method: String, token: String?) async throws -> Data {
        guard let baseURL else { throw APIError.notConfigured }
        var request = URLRequest(url: baseURL.appendingPathComponent(path), timeoutInterval: 15)
        request.httpMethod = method
        if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw APIError.badResponse }
        if http.statusCode == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(http.statusCode) else { throw APIError.badResponse }
        return data
    }
}
