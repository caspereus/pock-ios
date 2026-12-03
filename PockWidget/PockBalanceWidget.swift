//
//  PockBalanceWidget.swift
//  PockWidget
//

import SwiftUI
import WidgetKit

struct PockWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct PockTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> PockWidgetEntry {
        PockWidgetEntry(date: .now, snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (PockWidgetEntry) -> Void) {
        if context.isPreview {
            completion(PockWidgetEntry(date: .now, snapshot: .preview))
            return
        }
        completion(currentEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PockWidgetEntry>) -> Void) {
        let entry = context.isPreview ? PockWidgetEntry(date: .now, snapshot: .preview) : currentEntry()
        let calendar = Calendar.current
        let nextRefresh = calendar.nextDate(
            after: .now,
            matching: DateComponents(hour: 0, minute: 5),
            matchingPolicy: .nextTime
        ) ?? calendar.date(byAdding: .hour, value: 1, to: .now) ?? .now.addingTimeInterval(3_600)

        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func currentEntry() -> PockWidgetEntry {
        PockWidgetEntry(date: .now, snapshot: WidgetSnapshotStore.load() ?? .empty)
    }
}

struct PockBalanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.balance, provider: PockTimelineProvider()) { entry in
            PockWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("This month")
        .description("Balance, income, and spending for the current month.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PockWidgetEntryView: View {
    var entry: PockWidgetEntry

    var body: some View {
        SmallBalanceWidget(snapshot: entry.snapshot)
            .environment(\.locale, AppLanguage.stored.resolvedLocale)
            .environment(\.calendar, AppLanguage.stored.calendar)
    }
}

#Preview("Small", as: .systemSmall) {
    PockBalanceWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .preview)
}
