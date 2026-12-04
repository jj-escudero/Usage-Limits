import SwiftUI
import WidgetKit

struct UsageEntry: TimelineEntry {
    let date: Date
    let saved: SavedUsage?
}

struct UsageProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: .now, saved: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        completion(UsageEntry(date: .now, saved: SharedStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        completion(
            Timeline(
                entries: [UsageEntry(date: .now, saved: SharedStore.load())],
                policy: .after(.now.addingTimeInterval(20))))
    }
}

@main struct UsageLimitsExtension: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UsageLimitsExtension", provider: UsageProvider()) { entry in
            UsageView(saved: entry.saved, compact: true)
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
}
