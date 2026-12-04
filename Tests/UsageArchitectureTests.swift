import Foundation

private enum TestFailure: Error {
    case remote, local
}

private struct MockClaudeCredentials: ClaudeCredentialReading {
    func accessToken() throws -> String {
        "test-token"
    }
}

private struct MockClaudeTransport: ClaudeUsageTransport {
    let status: Int
    let body: String
    var headers: [String: String] = [:]

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        guard request.url?.absoluteString == "https://api.anthropic.com/api/oauth/usage",
              request.value(forHTTPHeaderField: "Authorization") == "Bearer test-token",
              request.value(forHTTPHeaderField: "anthropic-beta") == "oauth-2025-04-20"
        else {
            fatalError("Incorrect Claude request")
        }

        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
        return (Data(body.utf8), response)
    }
}

private struct MockRemote: UsageRemoteDataSource {
    var fail = false

    func isLoggedIn() async throws -> Bool {
        true
    }

    func connect() async throws {
    }

    func readUsage() async throws -> RateSnapshot {
        if fail {
            throw TestFailure.remote
        }
        return RateSnapshot(
            primary: UsageWindow(usedPercent: 25, windowDurationMins: 300, resetsAt: nil), secondary: nil, planType: nil
        )
    }
}

private final class MockLocal: UsageLocalDataSource, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: SavedUsage?
    var fail = false

    func load() -> SavedUsage? {
        lock.lock()
        defer {
            lock.unlock()
        }

        return stored
    }

    func save(_ usage: SavedUsage) throws {
        lock.lock()
        defer {
            lock.unlock()
        }

        if fail {
            throw TestFailure.local
        }
        stored = usage
    }
}

@main private struct UsageArchitectureTests {
    static func main() async throws {
        let local = MockLocal()
        let repository: any UsageRepository = DefaultUsageRepository(remote: MockRemote(), local: local)
        let cases: any UsageUseCasesProtocol = UsageUseCases(repository: repository)
        guard try await cases.isLoggedIn()
        else {
            fatalError("Session check failed")
        }
        try await cases.connect()
        let updated = try await cases.refreshUsage()
        guard updated.snapshot?.fiveHours?.remaining == 75,
              cases.cachedUsage()?.snapshot?.fiveHours?.remaining == 75
        else {
            fatalError("Refresh did not save the real snapshot")
        }
        let failed: any UsageUseCasesProtocol = UsageUseCases(
            repository: DefaultUsageRepository(remote: MockRemote(fail: true), local: local))
        do {
            _ = try await failed.refreshUsage()
            fatalError("Expected remote failure")
        } catch TestFailure.remote {}
        guard cases.cachedUsage()?.snapshot?.fiveHours?.remaining == 75
        else {
            fatalError("Remote error must preserve the cached snapshot")
        }
        local.fail = true
        do {
            _ = try await cases.refreshUsage()
            fatalError("Expected local failure")
        } catch TestFailure.local {}
        try testClaudeStatusLine()
        try testClaudeSetup()
        try await testClaudeEndpoint()
        try testClaudeSpending()
        print("Usage architecture tests passed")
    }

    private static func testClaudeSpending() throws {
        let body = #"{"spend":{"enabled":true,"used":{"amount_minor":2550,"currency":"USD","exponent":2},"limit":{"amount_minor":10000,"currency":"USD","exponent":2}},"limits":[{"kind":"spend","group":"monthly","is_active":true,"resets_at":"2027-01-01T00:00:00Z"},{"kind":"daily_all","percent":25,"resets_at":"2026-12-05T00:00:00Z"}]}"#
        let payload = try JSONDecoder().decode(ClaudeUsageResponse.self, from: Data(body.utf8))
        guard let snapshot = payload.snapshot,
              snapshot.spend?.used == 25.5,
              snapshot.spend?.limit == 100,
              snapshot.spend?.currency == "USD",
              snapshot.spend?.resetDate != nil,
              snapshot.daily?.remaining == 75
        else {
            fatalError("Claude spend and daily limits were not decoded")
        }

        let extra = #"{"extra_usage":{"is_enabled":true,"used_credits":500,"monthly_limit":10000,"currency":"USD","decimal_places":2}}"#
        let fallback = try JSONDecoder().decode(ClaudeUsageResponse.self, from: Data(extra.utf8))
        guard fallback.snapshot?.spend?.used == 5,
              fallback.snapshot?.spend?.limit == 100,
              fallback.snapshot?.spend?.resetDate == nil
        else {
            fatalError("Claude extra usage must use minor units and must not invent a reset")
        }

        let incompleteWindow = #"{"five_hour":{"utilization":null},"spend":{"enabled":true,"used":{"amount_minor":500,"currency":"USD","exponent":2}}}"#
        let partial = try JSONDecoder().decode(ClaudeUsageResponse.self, from: Data(incompleteWindow.utf8))
        guard partial.snapshot?.fiveHours == nil,
              partial.snapshot?.spend?.used == 5,
              partial.snapshot?.spend?.limit == nil
        else {
            fatalError("Missing windows or limits must not hide valid spending")
        }

        let missingCurrency = #"{"extra_usage":{"is_enabled":true,"used_credits":500,"monthly_limit":10000}}"#
        let unknown = try JSONDecoder().decode(ClaudeUsageResponse.self, from: Data(missingCurrency.utf8))
        guard unknown.snapshot == nil
        else {
            fatalError("Currency and scale must not be guessed")
        }

        let oldData = #"{"primary":null,"secondary":null,"planType":null}"#
        let oldSnapshot = try JSONDecoder().decode(RateSnapshot.self, from: Data(oldData.utf8))
        guard oldSnapshot.daily == nil,
              oldSnapshot.spend == nil
        else {
            fatalError("Previous snapshots must remain decodable")
        }
    }

    private static func testClaudeEndpoint() async throws {
        let body = #"{"five_hour":{"utilization":25,"resets_at":"2026-12-04T12:00:00.000Z"},"seven_day":{"utilization":40,"resets_at":"2026-12-10T12:00:00Z"}}"#
        let source = ClaudeUsageDataSource(credentials: MockClaudeCredentials(),
                                           transport: MockClaudeTransport(status: 200, body: body))
        let snapshot = try await source.readUsage()
        guard snapshot.fiveHours?.remaining == 75,
              snapshot.weekly?.remaining == 60,
              snapshot.fiveHours?.resetDate != nil,
              snapshot.weekly?.resetDate != nil
        else {
            fatalError("Claude endpoint response was not decoded")
        }

        let limited = ClaudeUsageDataSource(
            credentials: MockClaudeCredentials(),
            transport: MockClaudeTransport(status: 429, body: "", headers: ["Retry-After": "1200"])
        )
        do {
            _ = try await limited.readUsage()
            fatalError("Expected Claude rate limit error")
        } catch ClaudeUsageError.rateLimited(let retry) {
            guard retry == 1200
            else {
                fatalError("Retry-After was not respected")
            }
        }

        let unauthorized = ClaudeUsageDataSource(credentials: MockClaudeCredentials(),
                                                  transport: MockClaudeTransport(status: 401, body: ""))
        do {
            _ = try await unauthorized.readUsage()
            fatalError("Expected Claude authorization error")
        } catch ClaudeUsageError.unauthorized {
        }

        let empty = ClaudeUsageDataSource(credentials: MockClaudeCredentials(),
                                          transport: MockClaudeTransport(status: 200, body: "{}"))
        do {
            _ = try await empty.readUsage()
            fatalError("Missing windows must not be interpreted as zero")
        } catch ClaudeUsageError.missingLimits {
        }

        let serverError = ClaudeUsageDataSource(credentials: MockClaudeCredentials(),
                                                transport: MockClaudeTransport(status: 500, body: ""))
        do {
            _ = try await serverError.readUsage()
            fatalError("Expected Claude HTTP error")
        } catch ClaudeUsageError.httpStatus(let status) {
            guard status == 500
            else {
                fatalError("Incorrect Claude HTTP error")
            }
        }

        let invalid = ClaudeUsageDataSource(credentials: MockClaudeCredentials(),
                                            transport: MockClaudeTransport(status: 200, body: "not-json"))
        do {
            _ = try await invalid.readUsage()
            fatalError("Expected invalid Claude response")
        } catch ClaudeUsageError.invalidResponse {
        }
    }

    private static func testClaudeStatusLine() throws {
        let json = #"{"rate_limits":{"five_hour":{"used_percentage":25,"resets_at":123},"seven_day":{"used_percentage":40,"resets_at":456}}}"#
        let payload = try JSONDecoder().decode(ClaudeStatusLinePayload.self, from: Data(json.utf8))

        guard payload.snapshot?.fiveHours?.remaining == 75,
              payload.snapshot?.weekly?.remaining == 60
        else {
            fatalError("Claude windows were not decoded")
        }

        let missing = try JSONDecoder().decode(ClaudeStatusLinePayload.self, from: Data("{}".utf8))
        guard missing.snapshot == nil
        else {
            fatalError("Missing Claude limits must not be reported as zero")
        }
    }

    private static func testClaudeSetup() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.removeItem(at: directory)
        }

        let settings = directory.appendingPathComponent("settings.json")
        let setup = ClaudeStatusLineSetup(settingsURL: settings, helperURL: URL(fileURLWithPath: "/usr/bin/true"))
        try Data(#"{"model":"example"}"#.utf8).write(to: settings)
        try setup.installStatusLine()
        try setup.installStatusLine()

        let result = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as? [String: Any]
        guard result?["model"] as? String == "example",
              result?["statusLine"] != nil
        else {
            fatalError("Claude setup must preserve existing settings")
        }

        let existing = #"{"statusLine":{"type":"command","command":"existing"}}"#
        try Data(existing.utf8).write(to: settings)
        do {
            try setup.installStatusLine()
            fatalError("Existing status lines must not be overwritten")
        } catch ClaudeSetupError.existingStatusLine {
            guard try String(contentsOf: settings, encoding: .utf8) == existing
            else {
                fatalError("Existing status line was modified")
            }
        }
    }
}
