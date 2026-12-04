import SwiftUI

struct UsageView: View {
    let saved: SavedUsage?
    var compact = false
    var service: UsageService = .codex

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 4) {
            HStack {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(.mint)

                Text(service == .codex ? "Codex" : "Claude")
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
            } else if !compact {
                noDataMessage()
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
        .overlay(alignment: .center) {
            if compact,
               saved?.snapshot == nil {
                emptyStateView()
            }
        }
    }

    @ViewBuilder
    private func emptyStateView() -> some View {
        VStack(spacing: 4) {
            if service == .codex {
                loginPromptView()
            } else {
                noDataMessage()
            }
        }
        .multilineTextAlignment(.center)
    }

    private func noDataMessage() -> some View {
        Text(service == .claude ? L10n.claudeNoData : L10n.usageNoData)
            .font(.caption)
            .foregroundStyle(.secondary)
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
            Text(L10n.lastUpdated(updated.formatted(date: .omitted, time: .shortened)))
                .invalidatableContent(compact)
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
