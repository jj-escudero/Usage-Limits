import Foundation

struct DefaultUsageRepository: UsageRepository {
    private let remote: any UsageRemoteDataSource
    private let local: any UsageLocalDataSource

    init(remote: any UsageRemoteDataSource = CodexUsageDataSource(),
         local: any UsageLocalDataSource = AppGroupUsageDataSource()) {
        self.remote = remote
        self.local = local
    }

    func cachedUsage() -> SavedUsage? {
        local.load()
    }

    func isLoggedIn() async throws -> Bool {
        try await remote.isLoggedIn()
    }

    func connect() async throws {
        try await remote.connect()
    }

    func refreshUsage() async throws -> SavedUsage {
        let usage = SavedUsage(snapshot: try await remote.readUsage(),
                               updatedAt: .now,
                               message: nil,
                               isDemo: false)
        try local.save(usage)
        return usage
    }
}
