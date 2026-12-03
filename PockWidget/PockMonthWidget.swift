//
//  PockMonthWidget.swift
//  PockWidget
//

import SwiftUI
import WidgetKit

struct PockMonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetKind.month, provider: PockTimelineProvider()) { entry in
            PockMonthWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Month")
        .description("Month calendar. Red marks spending days; green marks income-only days.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

struct PockMonthWidgetEntryView: View {
    var entry: PockWidgetEntry

    var body: some View {
        SmallMonthWidget(snapshot: entry.snapshot)
            .environment(\.locale, AppLanguage.stored.resolvedLocale)
            .environment(\.calendar, AppLanguage.stored.calendar)
    }
}

#Preview("Income ahead", as: .systemSmall) {
    PockMonthWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .preview)
}

#Preview("Expense ahead", as: .systemSmall) {
    PockMonthWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: expenseAheadPreviewSnapshot)
}

#Preview("Empty", as: .systemSmall) {
    PockMonthWidget()
} timeline: {
    PockWidgetEntry(date: .now, snapshot: .empty)
}

private var expenseAheadPreviewSnapshot: WidgetSnapshot {
    var snapshot = WidgetSnapshot.preview
    snapshot.monthIncome = 2_000_000
    snapshot.monthExpense = 5_500_000
    snapshot.monthBalance = snapshot.monthIncome - snapshot.monthExpense
    return snapshot
}
