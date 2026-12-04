import Foundation

private enum TestFailure: Error {
    case remote, local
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
        print("Usage architecture tests passed")
    }
}
