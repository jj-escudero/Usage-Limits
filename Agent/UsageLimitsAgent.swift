import Foundation
import WidgetKit

@main struct UsageLimitsAgent {
    static func main() async {
        if CommandLine.arguments.dropFirst().first == "--claude-statusline" {
            captureClaudeStatus()
            return
        }

        guard let defaults = UserDefaults(suiteName: SharedStore.groupID)
        else {
            NSLog("UsageLimitsAgent: grupo compartido no disponible")
            exit(EXIT_FAILURE)
        }

        let refreshUsage: any UsageUseCasesProtocol = UsageUseCases(repository: DefaultUsageRepository())
        let claudeUsage: any UsageUseCasesProtocol = UsageUseCases(
            repository: DefaultUsageRepository(
                remote: ClaudeUsageDataSource(),
                local: AppGroupUsageDataSource(service: .claude)
            )
        )
        var lastRequest = defaults.string(forKey: SharedStore.refreshCompletedKey)
        var nextRefresh = ProcessInfo.processInfo.systemUptime
        var nextClaudeRefresh = ProcessInfo.processInfo.systemUptime + 600

        while true {
            let request = defaults.string(forKey: SharedStore.refreshRequestKey)
            let requested = request != nil && request != lastRequest

            if requested ||
               ProcessInfo.processInfo.systemUptime >= nextRefresh {
                do {
                    _ = try await refreshUsage.refreshUsage()
                    defaults.synchronize()
                    WidgetCenter.shared.reloadAllTimelines()
                } catch {
                    // Preserve the last successful snapshot on failed queries.
                    NSLog("UsageLimitsAgent: %@", error.localizedDescription)
                }

                if requested,
                   let request {
                    lastRequest = request
                    defaults.set(request, forKey: SharedStore.refreshCompletedKey)
                    defaults.synchronize()
                }

                nextRefresh = ProcessInfo.processInfo.systemUptime + 20
            }

            if SharedStore.claudeEnabled,
               ProcessInfo.processInfo.systemUptime >= nextClaudeRefresh {
                let retry = await refreshClaude(claudeUsage)
                nextClaudeRefresh = ProcessInfo.processInfo.systemUptime + retry
            }

            try? await Task.sleep(for: .seconds(1))
        }
    }

    private static func refreshClaude(_ useCases: any UsageUseCasesProtocol) async -> TimeInterval {
        do {
            _ = try await useCases.refreshUsage()
            WidgetCenter.shared.reloadAllTimelines()
            return 600
        } catch {
            let previous = useCases.cachedUsage()
            let saved = SavedUsage(
                snapshot: previous?.snapshot,
                updatedAt: previous?.updatedAt ?? .now,
                message: error.localizedDescription,
                isDemo: false
            )
            SharedStore.save(saved, service: .claude)
            WidgetCenter.shared.reloadAllTimelines()

            if case ClaudeUsageError.rateLimited(let retry) = error {
                return retry
            }

            return 3600
        }
    }

    private static func captureClaudeStatus() {
        guard !SharedStore.claudeEnabled
        else {
            return
        }

        guard let data = try? FileHandle.standardInput.readToEnd(),
              data.count <= 1_048_576,
              let payload = try? JSONDecoder().decode(ClaudeStatusLinePayload.self, from: data),
              let snapshot = payload.snapshot
        else {
            return
        }

        let previous = SharedStore.load(service: .claude)

        if previous?.snapshot == snapshot,
           let previous,
           Date().timeIntervalSince(previous.updatedAt) < 300 {
            return
        }

        let saved = SavedUsage(snapshot: snapshot, updatedAt: .now, message: nil, isDemo: false)

        if SharedStore.save(saved, service: .claude) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
