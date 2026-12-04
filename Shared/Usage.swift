import Foundation

enum UsageService: String, Codable, Sendable {
    case codex
    case claude
}

struct UsageWindow: Codable, Equatable, Sendable {
    let usedPercent: Double
    let windowDurationMins: Int?
    let resetsAt: TimeInterval?

    var remaining: Double {
        min(100, max(0, 100 - usedPercent))
    }

    var resetDate: Date? {
        resetsAt.map { Date(timeIntervalSince1970: $0) }
    }
}

struct SpendUsage: Codable, Equatable, Sendable {
    let used: Double
    let limit: Double?
    let currency: String
    let resetsAt: TimeInterval?

    var resetDate: Date? {
        resetsAt.map { Date(timeIntervalSince1970: $0) }
    }
}

struct RateSnapshot: Codable, Equatable, Sendable {
    let primary: UsageWindow?
    let secondary: UsageWindow?
    let planType: String?
    var daily: UsageWindow? = nil
    var spend: SpendUsage? = nil

    var fiveHours: UsageWindow? {
        [primary, secondary].compactMap { $0 }.first { $0.windowDurationMins == 300 }
    }

    var weekly: UsageWindow? {
        [primary, secondary].compactMap { $0 }.first { $0.windowDurationMins == 10080 }
    }
}

struct RPCResponse: Decodable {
    struct Payload: Decodable {
        let rateLimits: RateSnapshot
        let rateLimitsByLimitId: [String: RateSnapshot]?
    }

    struct Failure: Decodable {
        let message: String
    }

    let id: Int?
    let result: Payload?
    let error: Failure?

    var snapshot: RateSnapshot? {
        result?.rateLimitsByLimitId?["codex"] ?? result?.rateLimits
    }
}

struct SavedUsage: Codable, Sendable {
    let snapshot: RateSnapshot?
    let updatedAt: Date
    let message: String?
    let isDemo: Bool
}

enum SharedStore {
    static let groupID = "B9BHHLUPY7.com.jjescudero.usagelimits"
    static let key = "usage.snapshot.v1"
    static let claudeKey = "usage.claude.snapshot.v1"
    static let claudeEnabledKey = "usage.claude.endpoint.enabled.v1"
    static let refreshRequestKey = "usage.refresh.request.v1"
    static let refreshCompletedKey = "usage.refresh.completed.v1"

    static var claudeEnabled: Bool {
        UserDefaults(suiteName: groupID)?.bool(forKey: claudeEnabledKey) ?? false
    }

    @discardableResult
    static func enableClaude() -> Bool {
        guard let defaults = UserDefaults(suiteName: groupID)
        else {
            return false
        }

        defaults.set(true, forKey: claudeEnabledKey)
        return true
    }

    static func load(service: UsageService = .codex) -> SavedUsage? {
        guard let data = UserDefaults(suiteName: groupID)?.data(forKey: storageKey(for: service))
        else {
            return nil
        }

        return try? JSONDecoder().decode(SavedUsage.self, from: data)
    }

    @discardableResult
    static func save(_ value: SavedUsage, service: UsageService = .codex) -> Bool {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = try? JSONEncoder().encode(value)
        else {
            return false
        }

        defaults.set(data, forKey: storageKey(for: service))
        return true
    }

    private static func storageKey(for service: UsageService) -> String {
        switch service {
        case .codex:
            key
        case .claude:
            claudeKey
        }
    }
}
