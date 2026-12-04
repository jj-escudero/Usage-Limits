import AppKit
import ServiceManagement
import SwiftUI

struct BackgroundMenu<Model: UsageViewModelProtocol>: View {
    @ObservedObject var model: Model
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(L10n.menuOpen) {
            openWindow(id: "main")
            NSApplication.shared.activate(ignoringOtherApps: true)
        }

        if model.backgroundNeedsApproval {
            Button(L10n.menuBackgroundEnable) {
                SMAppService.openSystemSettingsLoginItems()
            }
        }

        Divider()

        Button(L10n.menuQuit) {
            NSApplication.shared.terminate(nil)
        }
    }
}

struct MainView<Model: UsageViewModelProtocol>: View {
    @ObservedObject var model: Model

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if model.showClaudeConnection {
                claudeConnectionView()
            } else {
                Button(L10n.claudeConnect) {
                    model.showClaudeSetup()
                }
            }

            UsageView(
                saved: model.showClaudeConnection ? model.claudeSaved : model.saved,
                service: model.showClaudeConnection ? .claude : .codex
            )
            .padding(20)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                if model.showClaudeConnection ? model.claudeConnecting : model.refreshing {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            ProgressView().controlSize(.regular)
                        }
                        .accessibilityLabel(Text(L10n.backgroundRefreshing))
                }
            }

            if !model.showClaudeConnection {
                codexSessionView()
            }

            if model.backgroundNeedsApproval {
                backgroundApprovalView()
            }

            if let error = model.backgroundError {
                Text(error).foregroundStyle(.red).font(.caption)
            }

            if !model.showClaudeConnection,
               let error = model.error {
                Text(error).foregroundStyle(.red).font(.caption)
            }
        }
        .padding(28)
        .frame(width: 440)
        .onAppear {
            model.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.registerBackgroundAgent()
        }
        .onOpenURL { url in
            if url.host == "claude" {
                model.showClaudeSetup()
                NSApplication.shared.activate(ignoringOtherApps: true)
            }

            if url.host == "refresh",
               model.loggedIn,
               !model.refreshing,
               !model.connecting {
                model.refresh()
            }
        }
    }

    @ViewBuilder
    private func claudeConnectionView() -> some View {
        Button(L10n.returnToCodex) {
            model.showCodex()
        }

        Text(L10n.claudeConnect)
            .font(.headline)

        Text(L10n.claudeInstructions)
            .font(.caption)
            .fixedSize(horizontal: false, vertical: true)

        Button(L10n.claudeOpenTerminal) {
            if let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
                NSWorkspace.shared.openApplication(at: terminal, configuration: NSWorkspace.OpenConfiguration())
            }
        }

        Text(L10n.claudeStatusLineInstructions)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

        Button(L10n.claudeConfigure) {
            model.configureClaude()
        }
        .disabled(model.claudeConnecting)

        if let message = model.claudeSetupMessage {
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func codexSessionView() -> some View {
        if model.checkingSession {
            ProgressView(L10n.sessionChecking).controlSize(.small)
        } else if !model.loggedIn {
            sessionConnectionView()
        }
    }

    @ViewBuilder
    private func sessionConnectionView() -> some View {
        Button(model.connecting ? L10n.sessionConnecting : L10n.sessionConnect) {
            model.connect()
        }
        .disabled(model.connecting || model.refreshing)

        Text(L10n.sessionInstructions)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func backgroundApprovalView() -> some View {
        Button(L10n.backgroundAllow) {
            SMAppService.openSystemSettingsLoginItems()
        }

        Text(L10n.backgroundInstructions)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

}
