import Foundation
import Security

protocol ClaudeCredentialReading: Sendable {
    func accessToken() throws -> String
}

struct ClaudeCredentialReader: ClaudeCredentialReading {
    private struct Credentials: Decodable {
        struct OAuth: Decodable {
            let accessToken: String
        }

        let claudeAiOauth: OAuth
    }

    func accessToken() throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Code-credentials",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        let data: Data

        if status == errSecSuccess,
           let stored = result as? Data {
            data = stored
        } else if status == errSecItemNotFound {
            let path = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".claude/.credentials.json")
            guard let stored = try? Data(contentsOf: path)
            else {
                throw ClaudeUsageError.credentialsUnavailable
            }
            data = stored
        } else {
            throw ClaudeUsageError.credentialsUnavailable
        }

        guard let credentials = try? JSONDecoder().decode(Credentials.self, from: data),
              !credentials.claudeAiOauth.accessToken.isEmpty
        else {
            throw ClaudeUsageError.credentialsUnavailable
        }

        return credentials.claudeAiOauth.accessToken
    }
}

struct ClaudeUsageResponse: Decodable {
    struct Money: Decodable {
        let amountMinor: Double
        let currency: String
        let exponent: Int

        enum CodingKeys: String, CodingKey {
            case amountMinor = "amount_minor"
            case currency
            case exponent
        }

        var amount: Double? {
            guard amountMinor.isFinite,
                  amountMinor >= 0,
                  (0...6).contains(exponent),
                  currency.count == 3
            else {
                return nil
            }

            return amountMinor / pow(10, Double(exponent))
        }
    }

    struct Spend: Decodable {
        let used: Money?
        let limit: Money?
        let enabled: Bool?
    }

    struct ExtraUsage: Decodable {
        let isEnabled: Bool?
        let monthlyLimit: Double?
        let usedCredits: Double?
        let currency: String?
        let decimalPlaces: Int?

        enum CodingKeys: String, CodingKey {
            case isEnabled = "is_enabled"
            case monthlyLimit = "monthly_limit"
            case usedCredits = "used_credits"
            case currency
            case decimalPlaces = "decimal_places"
        }
    }

    struct Limit: Decodable {
        let kind: String?
        let group: String?
        let percent: Double?
        let resetsAt: String?
        let isActive: Bool?

        enum CodingKeys: String, CodingKey {
            case kind, group, percent
            case resetsAt = "resets_at"
            case isActive = "is_active"
        }

        func usageWindow(minutes: Int) -> UsageWindow? {
            guard let percent,
                  percent.isFinite,
                  (0...100).contains(percent)
            else {
                return nil
            }

            return UsageWindow(usedPercent: percent, windowDurationMins: minutes,
                               resetsAt: ClaudeUsageResponse.parseDate(resetsAt))
        }
    }

    struct Window: Decodable {
        let utilization: Double?
        let resetsAt: String?

        enum CodingKeys: String, CodingKey {
            case utilization
            case resetsAt = "resets_at"
        }

        func usageWindow(minutes: Int) -> UsageWindow? {
            guard let utilization,
                  utilization.isFinite,
                  (0...100).contains(utilization)
            else {
                return nil
            }

            return UsageWindow(usedPercent: utilization, windowDurationMins: minutes, resetsAt: resetTime())
        }

        private func resetTime() -> TimeInterval? {
            guard let resetsAt
            else {
                return nil
            }

            return ClaudeUsageResponse.parseDate(resetsAt)
        }
    }

    let fiveHour: Window?
    let sevenDay: Window?
    let extraUsage: ExtraUsage?
    let spend: Spend?
    let limits: [Limit]?

    enum CodingKeys: String, CodingKey {
        case fiveHour = "five_hour"
        case sevenDay = "seven_day"
        case extraUsage = "extra_usage"
        case spend, limits
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        fiveHour = try? container.decode(Window.self, forKey: .fiveHour)
        sevenDay = try? container.decode(Window.self, forKey: .sevenDay)
        extraUsage = try? container.decode(ExtraUsage.self, forKey: .extraUsage)
        spend = try? container.decode(Spend.self, forKey: .spend)
        limits = try? container.decode([Limit].self, forKey: .limits)
    }

    var snapshot: RateSnapshot? {
        let fiveHours = fiveHour?.usageWindow(minutes: 300) ?? window(kind: "session", minutes: 300)
        let weekly = sevenDay?.usageWindow(minutes: 10080) ?? window(kind: "weekly_all", minutes: 10080)
        let daily = window(kind: "daily_all", minutes: 1440)
        let spending = spendUsage()

        guard fiveHours != nil ||
              weekly != nil ||
              daily != nil ||
              spending != nil
        else {
            return nil
        }

        return RateSnapshot(primary: fiveHours, secondary: weekly, planType: nil, daily: daily, spend: spending)
    }

    private func window(kind: String, minutes: Int) -> UsageWindow? {
        limits?.first { $0.kind == kind }?.usageWindow(minutes: minutes)
    }

    private func spendUsage() -> SpendUsage? {
        let reset = limits?.first { $0.kind == "spend" && $0.group == "monthly" && $0.isActive == true }
        let resetTime = Self.parseDate(reset?.resetsAt)

        if let spend,
           spend.enabled == true,
           let used = spend.used,
           let amount = used.amount {
            let limit = spend.limit.flatMap { money in
                money.currency.uppercased() == used.currency.uppercased() ? money.amount : nil
            }
            return SpendUsage(used: amount, limit: limit, currency: used.currency.uppercased(), resetsAt: resetTime)
        }

        guard let extraUsage,
              extraUsage.isEnabled == true,
              let used = extraUsage.usedCredits,
              used.isFinite,
              used >= 0,
              let currency = extraUsage.currency,
              currency.count == 3,
              let exponent = extraUsage.decimalPlaces,
              (0...6).contains(exponent)
        else {
            return nil
        }

        let divisor = pow(10, Double(exponent))
        let limit = extraUsage.monthlyLimit.flatMap { $0.isFinite && $0 >= 0 ? $0 / divisor : nil }
        return SpendUsage(used: used / divisor, limit: limit, currency: currency.uppercased(), resetsAt: resetTime)
    }

    private static func parseDate(_ value: String?) -> TimeInterval? {
        guard let value
        else {
            return nil
        }

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fractional = formatter.date(from: value)
        formatter.formatOptions = [.withInternetDateTime]
        return (fractional ?? formatter.date(from: value))?.timeIntervalSince1970
    }
}

enum ClaudeUsageError: LocalizedError {
    case credentialsUnavailable
    case unauthorized
    case rateLimited(TimeInterval)
    case unavailable
    case httpStatus(Int)
    case invalidResponse
    case missingLimits(String)

    var errorDescription: String? {
        switch self {
        case .credentialsUnavailable:
            L10n.claudeCredentialsUnavailable
        case .unauthorized:
            L10n.claudeUnauthorized
        case .rateLimited:
            L10n.claudeRateLimited
        case .unavailable:
            L10n.claudeUsageUnavailable
        case .httpStatus(let status):
            L10n.claudeHTTPStatus(status)
        case .invalidResponse:
            L10n.claudeInvalidResponse
        case .missingLimits(let diagnostic):
            L10n.claudeMissingLimits(diagnostic)
        }
    }
}

private final class ClaudeRedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

protocol ClaudeUsageTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

struct ClaudeURLSessionTransport: ClaudeUsageTransport {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        let session = URLSession(configuration: configuration, delegate: ClaudeRedirectGuard(), delegateQueue: nil)
        defer {
            session.invalidateAndCancel()
        }

        return try await session.data(for: request)
    }
}

struct ClaudeUsageDataSource: UsageRemoteDataSource {
    private let credentials: any ClaudeCredentialReading
    private let transport: any ClaudeUsageTransport

    init(credentials: any ClaudeCredentialReading = ClaudeCredentialReader(),
         transport: any ClaudeUsageTransport = ClaudeURLSessionTransport()) {
        self.credentials = credentials
        self.transport = transport
    }

    func isLoggedIn() async throws -> Bool {
        try await Task.detached {
            _ = try credentials.accessToken()
            return true
        }.value
    }

    func connect() async throws {
        _ = try await isLoggedIn()
    }

    func readUsage() async throws -> RateSnapshot {
        let token = try await Task.detached {
            try credentials.accessToken()
        }.value
        let url = URL(string: "https://api.anthropic.com/api/oauth/usage")!
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await transport.data(for: request)
        guard let response = response as? HTTPURLResponse
        else {
            throw ClaudeUsageError.unavailable
        }

        try checkStatus(response)
        guard let payload = try? JSONDecoder().decode(ClaudeUsageResponse.self, from: data)
        else {
            throw ClaudeUsageError.invalidResponse
        }

        guard let snapshot = payload.snapshot
        else {
            throw ClaudeUsageError.missingLimits(Self.responseFields(data))
        }

        return snapshot
    }

    private static func responseFields(_ data: Data) -> String {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        else {
            return L10n.claudeFieldsUnavailable
        }

        let paths = [
            ["spend"], ["spend", "used"], ["spend", "limit"],
            ["extra_usage"], ["extra_usage", "used_credits"], ["extra_usage", "monthly_limit"],
            ["extra_usage", "currency"], ["extra_usage", "decimal_places"], ["limits"],
        ]
        return paths.map { path in
            "\(path.joined(separator: ".")): \(fieldStatus(path, in: object))"
        }.joined(separator: ", ")
    }

    private static func fieldStatus(_ path: [String], in object: [String: Any]) -> String {
        var current: Any = object

        for key in path {
            guard let dictionary = current as? [String: Any],
                  let value = dictionary[key]
            else {
                return L10n.claudeFieldAbsent
            }

            if value is NSNull {
                return L10n.claudeFieldNull
            }
            current = value
        }

        return L10n.claudeFieldPresent
    }

    private func checkStatus(_ response: HTTPURLResponse) throws {
        switch response.statusCode {
        case 200:
            return
        case 401, 403:
            throw ClaudeUsageError.unauthorized
        case 429:
            let retry = retryDelay(response.value(forHTTPHeaderField: "Retry-After"))
            throw ClaudeUsageError.rateLimited(max(600, retry))
        default:
            throw ClaudeUsageError.httpStatus(response.statusCode)
        }
    }

    private func retryDelay(_ value: String?) -> TimeInterval {
        guard let value
        else {
            return 600
        }

        if let seconds = TimeInterval(value),
           seconds.isFinite,
           seconds >= 0 {
            return seconds
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: value)?.timeIntervalSinceNow ?? 600
    }
}
