import Foundation

/// Contract used by the presentation layer and the background agent.
protocol UsageRepository: Sendable {
    func cachedUsage() -> SavedUsage?
    func isLoggedIn() async throws -> Bool
    func connect() async throws
    func refreshUsage() async throws -> SavedUsage
}
