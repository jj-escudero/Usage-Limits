import Foundation
import Combine
import WidgetKit

@MainActor protocol UsageViewModelProtocol: ObservableObject {
    var saved: SavedUsage? { get }
    var refreshing: Bool { get }
    var connecting: Bool { get }
    var checkingSession: Bool { get }
    var loggedIn: Bool { get }
    var backgroundNeedsApproval: Bool { get }
    var backgroundError: String? { get }
    var error: String? { get }
    func start()
    func connect()
    func refresh()
    func registerBackgroundAgent()
}

@MainActor final class UsageViewModel: UsageViewModelProtocol {
    @Published var saved: SavedUsage?
    @Published var refreshing = false
    @Published var connecting = false
    @Published var checkingSession = true
    @Published var loggedIn = false
    @Published var backgroundNeedsApproval = false
    @Published var backgroundError: String?
    @Published var error: String?
    private var started = false
    private let useCases: any UsageUseCasesProtocol
    private let backgroundAgent: any BackgroundAgentManaging

    init(useCases: any UsageUseCasesProtocol = UsageUseCases(repository: DefaultUsageRepository()),
         backgroundAgent: any BackgroundAgentManaging = BackgroundAgentManager()) {
        self.useCases = useCases
        self.backgroundAgent = backgroundAgent
        self.saved = useCases.cachedUsage()
    }

    func registerBackgroundAgent() {
        let status = backgroundAgent.register()
        backgroundNeedsApproval = status.needsApproval
        backgroundError = status.error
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
