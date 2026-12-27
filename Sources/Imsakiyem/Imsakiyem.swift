import Foundation

public enum SDKError: Error, Equatable {
    case invalidInput, invalidResponse
    case http(Int)
    case retryAfter(Int)
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

public actor Imsakiyem {
    public enum Period: String, Sendable { case daily, weekly, monthly, yearly }
    typealias Send = (URLRequest) async throws -> (Data, HTTPURLResponse)
    private let send: Send
    private let now: () -> TimeInterval
    private var cached: (URL, TimeInterval, Data)?
    private var waitUntil: TimeInterval = 0

    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 12
        let transport = URLSession(configuration: config)
        send = { request in
            let (data, response) = try await transport.data(for: request, delegate: NoRedirect())
            guard let http = response as? HTTPURLResponse else { throw SDKError.invalidResponse }
            return (data, http)
        }
        now = { ProcessInfo.processInfo.systemUptime }
    }

    init(send: @escaping Send, now: @escaping () -> TimeInterval) {
        self.send = send
        self.now = now
    }

    private func checkQuota() throws {
        let remaining = waitUntil - now()
        if remaining > 0 { throw SDKError.retryAfter(Int(remaining.rounded(.up))) }
    }

    private func fetch(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try checkQuota()
        let (data, response) = try await send(request)
        if response.statusCode == 429 {
            let delay = Int(response.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 60
            waitUntil = max(waitUntil, now() + Double(min(86400, max(1, delay))))
            try checkQuota()
        }
        guard response.statusCode == 200 else { throw SDKError.http(response.statusCode) }
        return (data, response)
    }

    public func prayerTimes(district: String, date: String? = nil, period: Period = .daily) async throws -> Data {
        guard district.range(of: "^[0-9]{1,12}$", options: .regularExpression) != nil else { throw SDKError.invalidInput }
        var parts = URLComponents(string: "https://ezanvakti.imsakiyem.com" + "/api/v2/times")!
        var query = [URLQueryItem(name: "district", value: district), URLQueryItem(name: "period", value: period.rawValue)]
        if let date {
            guard date.range(of: "^[0-9]{4}-[0-9]{2}-[0-9]{2}$", options: .regularExpression) != nil else { throw SDKError.invalidInput }
            query.append(URLQueryItem(name: "date", value: date))
        }
        parts.queryItems = query
        guard let url = parts.url else { throw SDKError.invalidInput }
        if let cached, cached.0 == url, cached.1 > now() { return cached.2 }
        try checkQuota()
        let (data, response) = try await fetch(URLRequest(url: url))
        struct Result: Decodable { let success: Bool }
        guard try JSONDecoder().decode(Result.self, from: data).success else { throw SDKError.invalidResponse }
        let control = (response.value(forHTTPHeaderField: "Cache-Control") ?? "").lowercased()
        let fields = control.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        if date != nil, !control.contains("no-store"), !control.contains("no-cache"),
           let age = fields.first(where: { $0.hasPrefix("max-age=") }),
           let ttl = Int(age.dropFirst(8)), ttl > 0 {
            cached = (url, now() + Double(min(300, ttl)), data)
        }
        return data
    }
}
