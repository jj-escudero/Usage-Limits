import Foundation
import Combine
import WidgetKit

@MainActor protocol UsageViewModelProtocol: ObservableObject {
    var saved: SavedUsage? { get }
    var claudeSaved: SavedUsage? { get }
    var refreshing: Bool { get }
    var connecting: Bool { get }
    var checkingSession: Bool { get }
    var loggedIn: Bool { get }
    var backgroundNeedsApproval: Bool { get }
    var backgroundError: String? { get }
    var error: String? { get }
    var showClaudeConnection: Bool { get }
    var claudeSetupMessage: String? { get }
    var claudeConnecting: Bool { get }
    func start()
    func connect()
    func refresh()
    func registerBackgroundAgent()
    func showClaudeSetup()
    func showCodex()
    func configureClaude()
}

@MainActor final class UsageViewModel: UsageViewModelProtocol {
    @Published var saved: SavedUsage?
    @Published var claudeSaved: SavedUsage?
    @Published var refreshing = false
    @Published var connecting = false
    @Published var checkingSession = true
    @Published var loggedIn = false
    @Published var backgroundNeedsApproval = false
    @Published var backgroundError: String?
    @Published var error: String?
    @Published var showClaudeConnection = false
    @Published var claudeSetupMessage: String?
    @Published var claudeConnecting = false
    private var started = false
    private let useCases: any UsageUseCasesProtocol
    private let backgroundAgent: any BackgroundAgentManaging
    private let claudeUsage: any UsageUseCasesProtocol

    init(useCases: any UsageUseCasesProtocol = UsageUseCases(repository: DefaultUsageRepository()),
         backgroundAgent: any BackgroundAgentManaging = BackgroundAgentManager(),
         claudeUsage: any UsageUseCasesProtocol = UsageUseCases(
             repository: DefaultUsageRepository(
                 remote: ClaudeUsageDataSource(),
                 local: AppGroupUsageDataSource(service: .claude)
             )
         )) {
        self.useCases = useCases
        self.backgroundAgent = backgroundAgent
        self.claudeUsage = claudeUsage
        self.saved = useCases.cachedUsage()
        self.claudeSaved = claudeUsage.cachedUsage()
    }

    func registerBackgroundAgent() {
        let status = backgroundAgent.register()
        backgroundNeedsApproval = status.needsApproval
        backgroundError = status.error
    }

    func showClaudeSetup() {
        claudeSaved = claudeUsage.cachedUsage()
        showClaudeConnection = true
    }

    func showCodex() {
        showClaudeConnection = false
    }

    func configureClaude() {
        guard !claudeConnecting
        else {
            return
        }

        claudeConnecting = true
        claudeSetupMessage = nil

        Task {
            do {
                claudeSaved = try await claudeUsage.refreshUsage()
                guard SharedStore.enableClaude()
                else {
                    throw CodexError.failed(L10n.sharedSaveError)
                }
                claudeSetupMessage = L10n.claudeSetupSuccess
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                claudeSetupMessage = error.localizedDescription
            }

            claudeConnecting = false
        }
    }

    func start() {
        guard !started
        else {
            return
        }

        started = true
        registerBackgroundAgent()

        Task {
            do {
                loggedIn = try await useCases.isLoggedIn()
                checkingSession = false
                if loggedIn {
                    refresh()
                }
            } catch {
                checkingSession = false
                self.error = error.localizedDescription
            }
        }
    }

    func connect() {
        guard !connecting,
              !refreshing
        else {
            return
        }

        connecting = true
        error = nil

        Task {
            do {
                try await useCases.connect()
                loggedIn = true
                connecting = false
                refresh()
            } catch {
                self.error = error.localizedDescription
                connecting = false
            }
        }
    }

    func refresh() {
        guard !refreshing,
              !connecting
        else {
            return
        }

        refreshing = true
        error = nil

        Task {
            do {
                let next = try await useCases.refreshUsage()
                saved = next
                WidgetCenter.shared.reloadAllTimelines()
            } catch {
                self.error = error.localizedDescription
            }

            refreshing = false
        }
    }
}
