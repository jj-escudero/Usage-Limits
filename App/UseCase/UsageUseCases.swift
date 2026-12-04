import Foundation

protocol UsageUseCasesProtocol: Sendable {
    func cachedUsage() -> SavedUsage?
    func isLoggedIn() async throws -> Bool
    func connect() async throws
    func refreshUsage() async throws -> SavedUsage
}

struct UsageUseCases: UsageUseCasesProtocol {
    private let repository: any UsageRepository

    init(repository: any UsageRepository) {
        self.repository = repository
    }

    func cachedUsage() -> SavedUsage? {
        repository.cachedUsage()
    }

    func isLoggedIn() async throws -> Bool {
        try await repository.isLoggedIn()
    }

    func connect() async throws {
        try await repository.connect()
    }

    func refreshUsage() async throws -> SavedUsage {
        try await repository.refreshUsage()
    }
}

protocol ClaudeSetupUseCaseProtocol: Sendable {
    func installStatusLine() throws
}

struct ClaudeSetupUseCase: ClaudeSetupUseCaseProtocol {
    private let dataSource: any ClaudeSetupDataSource

    init(dataSource: any ClaudeSetupDataSource = ClaudeStatusLineSetup()) {
        self.dataSource = dataSource
    }

    func installStatusLine() throws {
        try dataSource.installStatusLine()
    }
}
