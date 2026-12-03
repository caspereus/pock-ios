//
//  HistoryDateRangeSheet.swift
//  Pock
//

import SwiftUI

/// Inclusive calendar-day range for History filtering.
struct HistoryDateRange: Equatable, Hashable {
    var start: Date
    var end: Date

    func normalized(calendar: Calendar = .current) -> HistoryDateRange {
        let startDay = calendar.startOfDay(for: start)
        let endDay = calendar.startOfDay(for: end)
        if startDay <= endDay {
            return HistoryDateRange(start: startDay, end: endDay)
        }
        return HistoryDateRange(start: endDay, end: startDay)
    }

    func interval(calendar: Calendar = .current) -> DateInterval {
        let range = normalized(calendar: calendar)
        let exclusiveEnd = calendar.date(byAdding: .day, value: 1, to: range.end)
            ?? range.end.addingTimeInterval(86_400)
        return DateInterval(start: range.start, end: exclusiveEnd)
    }

    func compactLabel(calendar: Calendar = .current) -> String {
        let range = normalized(calendar: calendar)
        if calendar.isDate(range.start, equalTo: range.end, toGranularity: .day) {
            return range.start.formatted(.dateTime.month(.abbreviated).day())
        }
        if calendar.isDate(range.start, equalTo: range.end, toGranularity: .year) {
            let start = range.start.formatted(.dateTime.month(.abbreviated).day())
            let end = range.end.formatted(.dateTime.month(.abbreviated).day())
            return "\(start) – \(end)"
        }
        let start = range.start.formatted(.dateTime.month(.abbreviated).day().year(.twoDigits))
        let end = range.end.formatted(.dateTime.month(.abbreviated).day().year(.twoDigits))
        return "\(start) – \(end)"
    }

    func detailLabel(calendar: Calendar = .current) -> String {
        let range = normalized(calendar: calendar)
        if calendar.isDate(range.start, equalTo: range.end, toGranularity: .day) {
            return range.start.formatted(.dateTime.month(.wide).day().year())
        }
        let start = range.start.formatted(.dateTime.month(.abbreviated).day().year())
        let end = range.end.formatted(.dateTime.month(.abbreviated).day().year())
        return "\(start) – \(end)"
    }
}

/// History date filter modes: calendar periods or a custom From / To range.
enum HistoryDatePeriod: String, CaseIterable, Identifiable, Hashable {
    case weekly
    case biWeekly
    case monthly
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: L10n.string("Weekly")
        case .biWeekly: L10n.string("Bi-weekly")
        case .monthly: L10n.string("Monthly")
        case .custom: L10n.string("Custom range")
        }
    }

    var subtitle: String {
        switch self {
        case .weekly: L10n.string("One calendar week")
        case .biWeekly: L10n.string("Two calendar weeks")
        case .monthly: L10n.string("One calendar month")
        case .custom: L10n.string("Pick any From and To dates")
        }
    }

    var navigatorPeriod: AppNavigatorPeriod? {
        switch self {
        case .weekly: .weekly
        case .biWeekly: .biWeekly
        case .monthly: .monthly
        case .custom: nil
        }
    }
}

/// Period presets plus optional From / To custom range (draft bindings).
struct HistoryDateFilterContent: View {
    @Binding var draftPeriod: HistoryDatePeriod
    @Binding var draftRange: HistoryDateRange?
    var suggestedRange: HistoryDateRange

    @State private var editingBound: Bound?

    private enum Bound: Identifiable {
        case start
        case end

        var id: Self { self }
    }

    private var draftStart: Date {
        draftRange?.start ?? suggestedRange.start
    }

    private var draftEnd: Date {
        draftRange?.end ?? suggestedRange.end
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            periodOptions

            if draftPeriod == .custom {
                customRangeSection
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.snappy(duration: 0.22), value: draftPeriod)
        .sheet(item: $editingBound) { bound in
            boundPickerSheet(bound)
        }
    }

    private var periodOptions: some View {
        VStack(spacing: 0) {
            ForEach(HistoryDatePeriod.allCases) { option in
                periodRow(option)
                    .appRowSeparator(visible: !HistoryDatePeriod.allCases.isLast(option))
            }
        }
        .appGrouped()
    }

    private func periodRow(_ option: HistoryDatePeriod) -> some View {
        let selected = draftPeriod == option

        return Button {
            draftPeriod = option
            if option == .custom, draftRange == nil {
                draftRange = suggestedRange.normalized()
            }
            if option != .custom {
                draftRange = nil
            }
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(.app(size: AppType.headline, weight: selected ? .semibold : .medium))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(option.subtitle)
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }

                Spacer(minLength: 8)

                if selected {
                    AppIcon(.check)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(option.title)
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityHint(option.subtitle)
    }

    private var customRangeSection: some View {
        VStack(spacing: 0) {
            dateRow(
                title: "From",
                date: draftStart,
                bound: .start
            )
            .appRowSeparator(visible: true)

            dateRow(
                title: "To",
                date: draftEnd,
                bound: .end
            )
        }
        .appGrouped()
    }

    private func dateRow(title: String, date: Date, bound: Bound) -> some View {
        Button {
            if draftRange == nil {
                draftRange = suggestedRange.normalized()
            }
            editingBound = bound
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                AppIcon(.calendar, size: 18)
                    .foregroundStyle(AppTheme.textSecondary)
                    .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)

                Text(title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer(minLength: 8)

                Text(date, format: .dateTime.day().month(.abbreviated).year())
                    .font(.app(size: AppType.footnote, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(date.formatted(.dateTime.day().month(.wide).year()))
    }

    private func boundPickerSheet(_ bound: Bound) -> some View {
        let title = bound == .start ? "From" : "To"
        return NavigationStack {
            DatePicker(
                title,
                selection: bound == .start ? startBinding : endBinding,
                displayedComponents: .date
            )
            .datePickerStyle(.graphical)
            .labelsHidden()
            .padding(SheetLayout.horizontal)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { editingBound = nil }
                }
            }
        }
        .sheetPresentation(.medium)
    }

    private var startBinding: Binding<Date> {
        Binding(
            get: { draftStart },
            set: { newValue in
                var next = (draftRange ?? suggestedRange).normalized()
                next.start = Calendar.current.startOfDay(for: newValue)
                if next.start > next.end {
                    next.end = next.start
                }
                draftRange = next
            }
        )
    }

    private var endBinding: Binding<Date> {
        Binding(
            get: { draftEnd },
            set: { newValue in
                var next = (draftRange ?? suggestedRange).normalized()
                next.end = Calendar.current.startOfDay(for: newValue)
                if next.end < next.start {
                    next.start = next.end
                }
                draftRange = next
            }
        )
    }
}

/// Period presets plus optional From / To custom range, with Reset and Apply.
struct HistoryDateRangeSheet: View {
    @Binding var period: HistoryDatePeriod
    @Binding var customRange: HistoryDateRange?
    var suggestedRange: HistoryDateRange

    @Environment(\.dismiss) private var dismiss
    @State private var draftPeriod: HistoryDatePeriod = .monthly
    @State private var draftRange: HistoryDateRange?

    private var canApply: Bool {
        if draftPeriod != period { return true }
        if draftPeriod == .custom {
            return draftRange?.normalized() != customRange?.normalized()
        }
        return false
    }

    private var canReset: Bool {
        draftPeriod != .monthly || draftRange != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
                .padding(.bottom, 8)

            ScrollView {
                HistoryDateFilterContent(
                    draftPeriod: $draftPeriod,
                    draftRange: $draftRange,
                    suggestedRange: suggestedRange
                )
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.bottom, 8)
            }

            AppSheetPrimaryButton("Apply", isEnabled: canApply) {
                applyDraft()
                dismiss()
            }
            .padding(.horizontal, SheetLayout.horizontal)
            .padding(.top, 12)
            .padding(.bottom, SheetLayout.bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppTheme.background.ignoresSafeArea())
        .sheetPresentation(.picker)
        .onAppear {
            draftPeriod = period
            draftRange = customRange
        }
        .sensoryFeedback(.selection, trigger: draftPeriod)
        .sensoryFeedback(.selection, trigger: draftRange)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Date")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            Button {
                draftPeriod = .monthly
                draftRange = nil
            } label: {
                Text("Reset")
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(canReset ? AppTheme.textPrimary : AppTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .overlay {
                        Capsule()
                            .strokeBorder(AppTheme.divider, lineWidth: 1)
                    }
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canReset)
            .accessibilityLabel("Reset date filter")
        }
    }

    private func applyDraft() {
        period = draftPeriod
        if draftPeriod == .custom {
            customRange = (draftRange ?? suggestedRange).normalized()
        } else {
            customRange = nil
        }
    }
}

#Preview("Date period") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            HistoryDateRangeSheet(
                period: .constant(.monthly),
                customRange: .constant(nil),
                suggestedRange: HistoryDateRange(
                    start: Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 1)) ?? .now,
                    end: .now
                )
            )
        }
        .preferredColorScheme(.light)
}
