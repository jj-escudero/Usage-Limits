import Foundation

protocol UsageRemoteDataSource: Sendable {
    func isLoggedIn() async throws -> Bool
    func connect() async throws
    func readUsage() async throws -> RateSnapshot
}

struct CodexUsageDataSource: UsageRemoteDataSource {
    func isLoggedIn() async throws -> Bool {
        try await Task.detached(priority: .userInitiated) {
            try CodexClient.isLoggedIn()
        }.value
    }

    func connect() async throws {
        try await Task.detached(priority: .userInitiated) {
            try CodexClient.login()
        }.value
    }

    func readUsage() async throws -> RateSnapshot {
        try await Task.detached(priority: .userInitiated) {
            try CodexClient.read()
        }.value
    }
}

protocol UsageLocalDataSource: Sendable {
    func load() -> SavedUsage?
    func save(_ usage: SavedUsage) throws
}

struct AppGroupUsageDataSource: UsageLocalDataSource {
    var service: UsageService = .codex

    func load() -> SavedUsage? {
        SharedStore.load(service: service)
    }

    func save(_ usage: SavedUsage) throws {
        guard SharedStore.save(usage, service: service)
        else {
            throw CodexError.failed(L10n.sharedSaveError)
        }
    }
}

struct ClaudeStatusLinePayload: Decodable {
    struct Window: Decodable {
        let usedPercentage: Double
        let resetsAt: TimeInterval?

        enum CodingKeys: String, CodingKey {
            case usedPercentage = "used_percentage"
            case resetsAt = "resets_at"
        }

        func usageWindow(minutes: Int) -> UsageWindow? {
            guard usedPercentage.isFinite,
                  (0...100).contains(usedPercentage)
            else {
                return nil
            }

            return UsageWindow(usedPercent: usedPercentage, windowDurationMins: minutes, resetsAt: resetsAt)
        }
    }

    struct Limits: Decodable {
        let fiveHour: Window?
        let sevenDay: Window?

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }
    }

    let rateLimits: Limits?

    enum CodingKeys: String, CodingKey {
        case rateLimits = "rate_limits"
    }

    var snapshot: RateSnapshot? {
        let fiveHours = rateLimits?.fiveHour?.usageWindow(minutes: 300)
        let weekly = rateLimits?.sevenDay?.usageWindow(minutes: 10080)

        guard fiveHours != nil || weekly != nil
        else {
            return nil
        }

        return RateSnapshot(primary: fiveHours, secondary: weekly, planType: nil)
    }
}

protocol ClaudeSetupDataSource: Sendable {
    func installStatusLine() throws
}

struct ClaudeStatusLineSetup: ClaudeSetupDataSource {
    let settingsURL: URL
    let helperURL: URL

    init(settingsURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/settings.json"),
         helperURL: URL = Bundle.main.bundleURL.appendingPathComponent("Contents/Library/Helpers/UsageLimitsAgent")) {
        self.settingsURL = settingsURL
        self.helperURL = helperURL
    }

    func installStatusLine() throws {
        let manager = FileManager.default
        var settings: [String: Any] = [:]

        if manager.fileExists(atPath: settingsURL.path) {
            let data = try Data(contentsOf: settingsURL)
            guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                throw ClaudeSetupError.invalidSettings
            }
            settings = object
        }

        let command = "'" + helperURL.path.replacingOccurrences(of: "'", with: "'\\''") + "' --claude-statusline"

        if let existing = settings["statusLine"] {
            guard let statusLine = existing as? [String: Any],
                  statusLine["command"] as? String == command
            else {
                throw ClaudeSetupError.existingStatusLine
            }
            return
        }

        guard manager.isExecutableFile(atPath: helperURL.path)
        else {
            throw ClaudeSetupError.helperUnavailable
        }

        settings["statusLine"] = ["type": "command", "command": command]
        let data = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
        try manager.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: settingsURL, options: .atomic)
    }
}

enum ClaudeSetupError: LocalizedError {
    case invalidSettings
    case existingStatusLine
    case helperUnavailable

    var errorDescription: String? {
        switch self {
        case .invalidSettings:
            L10n.claudeInvalidSettings
        case .existingStatusLine:
            L10n.claudeExistingStatusLine
        case .helperUnavailable:
            L10n.claudeHelperUnavailable
        }
    }
}
