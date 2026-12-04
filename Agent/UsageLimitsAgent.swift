import Foundation
import WidgetKit

@main struct UsageLimitsAgent {
    static func main() async {
        guard let defaults = UserDefaults(suiteName: SharedStore.groupID)
        else {
            NSLog("UsageLimitsAgent: grupo compartido no disponible")
            exit(EXIT_FAILURE)
        }

        let refreshUsage: any UsageUseCasesProtocol = UsageUseCases(repository: DefaultUsageRepository())
        var lastRequest = defaults.string(forKey: SharedStore.refreshCompletedKey)
        var nextRefresh = ProcessInfo.processInfo.systemUptime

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

            try? await Task.sleep(for: .seconds(1))
        }
    }
}
