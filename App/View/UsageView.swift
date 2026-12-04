import SwiftUI
import AppIntents

struct RefreshUsageIntent: AppIntent {
    static let title: LocalizedStringResource = "usage.refresh"
    static let description = IntentDescription("intent.refresh.description")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        guard let defaults = UserDefaults(suiteName: SharedStore.groupID)
        else {
            return .result()
        }

        let request = UUID().uuidString
        defaults.set(request, forKey: SharedStore.refreshRequestKey)
        defaults.synchronize()

        // The background agent handles the request; completion causes WidgetKit
        // to request a new timeline. Give a stalled CLI a bounded time to finish.

        for _ in 0..<40 {
            try await Task.sleep(for: .milliseconds(500))

            if defaults.string(forKey: SharedStore.refreshCompletedKey) == request {
                break
            }
        }

        return .result()
    }
}

struct UsageView: View {
    let saved: SavedUsage?
    var compact = false
    var onRefresh: (() -> Void)? = nil
    var refreshing = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 4) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(.mint)

                Text(L10n.usageTitle)
                    .font(.headline)

                Spacer()

                if saved?.isDemo == true {
                    Text(L10n.usageExample)
                        .font(.caption2.bold())
                        .foregroundStyle(.orange)
                }
            }
            .padding(.bottom, compact ? 0 : 12)

            if let snapshot = saved?.snapshot {
                snapshotView(snapshot)
            } else {
                if compact {
                    loginPromptView()
                } else {
                    Text(L10n.usageNoData)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let message = saved?.message {
                Text(message)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity,
               maxHeight: compact ? .infinity : nil,
               alignment: .topLeading)
    }

    @ViewBuilder
    private func snapshotView(_ snapshot: RateSnapshot) -> some View {
        VStack(alignment: .leading, spacing: compact ? 2 : 16) {
            if let fiveHours = snapshot.fiveHours {
                meter(L10n.usageFiveHours, window: fiveHours)
                    .invalidatableContent(compact)
            }

            meter(L10n.usageWeekly, window: snapshot.weekly)
                .invalidatableContent(compact)
        }
        .frame(maxWidth: .infinity,
               maxHeight: compact ? .infinity : nil,
               alignment: .center)

        if let updated = saved?.updatedAt {
            HStack(spacing: 6) {
                Text(L10n.lastUpdated(updated.formatted(date: .omitted, time: .shortened)))
                    .invalidatableContent(compact)

                if compact {
                    Button(intent: RefreshUsageIntent()) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(L10n.usageRefresh))
                } else if let onRefresh {
                    Button(action: onRefresh) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(.plain)
                    .disabled(refreshing)
                    .accessibilityLabel(Text(L10n.usageRefresh))
                    .help(L10n.usageRefresh)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func loginPromptView() -> some View {
        Link(destination: URL(string: "usagelimits://connect")!) {
            Label(L10n.sessionConnect, systemImage: "person.crop.circle.badge.plus")
        }
        .font(.caption.bold())

        Text(L10n.usageOpenToLogin)
            .font(.caption2)
            .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private func meterDetailsView(for window: UsageWindow) -> some View {
        ProgressView(value: window.remaining, total: 100)
            .tint(meterColor(for: window.remaining))

        if let date = window.resetDate {
            Text(L10n.nextReset(date.formatted(date: .abbreviated, time: .shortened)))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private func meterColor(for remaining: Double) -> Color {
        let percentage = Int(remaining.rounded())

        if percentage >= 60 {
            return .green
        }

        if percentage >= 16 {
            return .yellow
        }

        return .red
    }

    private func meter(_ title: String, window: UsageWindow?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption.weight(.medium))

                Spacer()

                if let window {
                    Text(L10n.remaining(Int(window.remaining.rounded())))
                        .font(.caption.bold())
                } else {
                    Text(L10n.usageUnavailable)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let window {
                meterDetailsView(for: window)
            }
        }
    }
}
