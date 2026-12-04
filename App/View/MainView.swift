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

        Button(L10n.menuRefresh) {
            model.refresh()
        }
        .disabled(!model.loggedIn || model.refreshing || model.connecting)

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
            UsageView(
                saved: model.saved,
                onRefresh: {
                    model.refresh()
                },
                refreshing: model.refreshing || model.connecting
            )
            .padding(20)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                if model.refreshing {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            ProgressView().controlSize(.regular)
                        }
                        .accessibilityLabel(Text(L10n.backgroundRefreshing))
                }
            }

            if model.checkingSession {
                ProgressView(L10n.sessionChecking).controlSize(.small)
            } else if !model.loggedIn {
                sessionConnectionView()
            }

            if model.backgroundNeedsApproval {
                backgroundApprovalView()
            }

            if let error = model.backgroundError {
                Text(error).foregroundStyle(.red).font(.caption)
            }

            if let error = model.error {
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
            if url.host == "refresh",
               model.loggedIn,
               !model.refreshing,
               !model.connecting {
                model.refresh()
            }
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
