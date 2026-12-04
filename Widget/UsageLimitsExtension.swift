import AppIntents
import SwiftUI
import WidgetKit

enum WidgetService: String, AppEnum {
    case codex
    case claude

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "widget.service")
    static let caseDisplayRepresentations: [WidgetService: DisplayRepresentation] = [
        .codex: "Codex",
        .claude: "Claude",
    ]

    var service: UsageService {
        switch self {
        case .codex:
            .codex
        case .claude:
            .claude
        }
    }
}

struct ConfigureUsageWidget: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "widget.configure"
    static let description = IntentDescription("widget.configure.description")

    @Parameter(title: "widget.service")
    var service: WidgetService?
}

struct UsageEntry: TimelineEntry {
    let date: Date
    let service: WidgetService?
    let saved: SavedUsage?
}

struct UsageProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: .now, service: nil, saved: nil)
    }

    func snapshot(for configuration: ConfigureUsageWidget, in context: Context) async -> UsageEntry {
        entry(for: configuration)
    }

    func timeline(for configuration: ConfigureUsageWidget, in context: Context) async -> Timeline<UsageEntry> {
        Timeline(entries: [entry(for: configuration)], policy: .after(.now.addingTimeInterval(300)))
    }

    private func entry(for configuration: ConfigureUsageWidget) -> UsageEntry {
        let saved = configuration.service.flatMap { SharedStore.load(service: $0.service) }
        return UsageEntry(date: .now, service: configuration.service, saved: saved)
    }
}

@main struct UsageLimitsExtension: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: "UsageLimitsExtension",
            intent: ConfigureUsageWidget.self,
            provider: UsageProvider()
        ) { entry in
            widgetContent(entry)
                .padding(.top, 9)
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .containerBackground(.background, for: .widget)
        }
        .contentMarginsDisabled()
        .configurationDisplayName("usage.title")
        .description("widget.description")
        .supportedFamilies([.systemMedium])
    }

    @ViewBuilder
    private func widgetContent(_ entry: UsageEntry) -> some View {
        if let service = entry.service {
            UsageView(saved: entry.saved, compact: true, service: service.service)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.widgetConfigure)
                    .font(.headline)

                Text(L10n.widgetConfigureInstructions)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
