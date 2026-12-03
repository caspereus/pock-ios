//
//  PockBudgetWidget.swift
//  PockWidget
//

import SwiftUI
import WidgetKit

struct PockBudgetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.budget, provider: PockTimelineProvider()) { entry in
            PockBudgetWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Budget")
        .description("Focus on your top category budget this month.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PockBudgetsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.budgets, provider: PockTimelineProvider()) { entry in
            PockBudgetsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Budgets")
        .description("See up to three category budgets at a glance.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PockBudgetWidgetEntryView: View {
    var entry: PockWidgetEntry

    var body: some View {
        SmallBudgetWidget(snapshot: entry.snapshot)
            .environment(\.locale, AppLanguage.stored.resolvedLocale)
            .environment(\.calendar, AppLanguage.stored.calendar)
    }
}

struct PockBudgetsWidgetEntryView: View {
    var entry: PockWidgetEntry

    var body: some View {
        SmallBudgetsWidget(snapshot: entry.snapshot)
            .environment(\.locale, AppLanguage.stored.resolvedLocale)
            .environment(\.calendar, AppLanguage.stored.calendar)
    }
}

#Preview("Budget", as: .systemSmall) {
    PockBudgetWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .preview)
}

#Preview("Budget empty", as: .systemSmall) {
    PockBudgetWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .empty)
}

#Preview("Budgets", as: .systemSmall) {
    PockBudgetsWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .preview)
}

#Preview("Budgets empty", as: .systemSmall) {
    PockBudgetsWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .empty)
}
