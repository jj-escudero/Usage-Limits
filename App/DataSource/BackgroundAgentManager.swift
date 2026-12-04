import Foundation
import ServiceManagement

struct BackgroundAgentStatus {
    let needsApproval: Bool
    let error: String?
}

@MainActor protocol BackgroundAgentManaging {
    func register() -> BackgroundAgentStatus
}

@MainActor final class BackgroundAgentManager: BackgroundAgentManaging {
    private let agent = SMAppService.agent(plistName: "com.jjescudero.usagelimits.agent.plist")

    func register() -> BackgroundAgentStatus {
        do {
            let migrationKey = "agent.interactive20.registered.v3"

            if !UserDefaults.standard.bool(forKey: migrationKey),
               agent.status == .enabled {
                try agent.unregister()
            }

            if agent.status == .notRegistered ||
               agent.status == .notFound {
                try agent.register()
            }

            if agent.status == .enabled {
                UserDefaults.standard.set(true, forKey: migrationKey)
            }

            return BackgroundAgentStatus(
                needsApproval: agent.status == .requiresApproval,
                error: agent.status == .notFound
                    ? L10n.backgroundNotFound : nil
            )
        } catch {
            return BackgroundAgentStatus(
                needsApproval: false,
                error: L10n.backgroundRegistrationError(error.localizedDescription)
            )
        }
    }
}
