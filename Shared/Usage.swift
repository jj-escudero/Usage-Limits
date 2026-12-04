import Foundation

struct UsageWindow: Codable, Sendable {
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

struct RateSnapshot: Codable, Sendable {
    let primary: UsageWindow?
    let secondary: UsageWindow?
    let planType: String?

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
    static let refreshRequestKey = "usage.refresh.request.v1"
    static let refreshCompletedKey = "usage.refresh.completed.v1"

    static func load() -> SavedUsage? {
        guard let data = UserDefaults(suiteName: groupID)?.data(forKey: key)
        else {
            return nil
        }

        return try? JSONDecoder().decode(SavedUsage.self, from: data)
    }

    @discardableResult
    static func save(_ value: SavedUsage) -> Bool {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = try? JSONEncoder().encode(value)
        else {
            return false
        }

        defaults.set(data, forKey: key)
        return true
    }
}
