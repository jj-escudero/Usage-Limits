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
    func load() -> SavedUsage? {
        SharedStore.load()
    }

    func save(_ usage: SavedUsage) throws {
        guard SharedStore.save(usage)
        else {
            throw CodexError.failed(L10n.sharedSaveError)
        }
    }
}
