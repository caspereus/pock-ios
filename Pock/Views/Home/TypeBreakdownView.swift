//
//  TypeBreakdownView.swift
//  Pock
//

import SwiftUI

struct TypeBreakdownView: View {
    @Environment(TransactionStore.self) private var store

    let type: TransactionType
    let interval: DateInterval
    let periodLabel: String
    var tripID: UUID? = nil

    @State private var showAddTransaction = false
    @State private var selectedCategory: SpendCategory?

    private var calendar: Calendar { .current }

    init(type: TransactionType, month: Date, tripID: UUID? = nil) {
        let calendar = Calendar.current
        self.type = type
        self.interval = calendar.dateInterval(of: .month, for: month)
            ?? DateInterval(start: calendar.startOfDay(for: month), duration: 86_400)
        self.periodLabel = calendar.isDate(month, equalTo: .now, toGranularity: .month)
            ? "This month"
            : month.formatted(.dateTime.month(.wide).year())
        self.tripID = tripID
    }

    init(type: TransactionType, interval: DateInterval, periodLabel: String, tripID: UUID? = nil) {
        self.type = type
        self.interval = interval
        self.periodLabel = periodLabel
        self.tripID = tripID
    }

    private var total: Double {
        store.total(for: type, in: interval, tripID: tripID)
    }

    private var transactions: [Transaction] {
        store.transactions(in: interval, tripID: tripID).filter { $0.matches(type) }
    }

    private var categories: [(SpendCategory, Double, Int)] {
        var totals: [SpendCategory: (Double, Int)] = [:]
        for transaction in transactions {
            let current = totals[transaction.category, default: (0, 0)]
            totals[transaction.category] = (current.0 + transaction.amount, current.1 + 1)
        }

        return totals
            .map { ($0.key, $0.value.0, $0.value.1) }
            .sorted { $0.1 > $1.1 }
    }

    private var addDate: Date {
        let now = Date.now
        if now >= interval.start && now < interval.end { return now }
        return calendar.date(byAdding: .second, value: -1, to: interval.end) ?? interval.start
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppLayout.section) {
                header

                if categories.isEmpty {
                    emptyState
                } else {
                    categoryList
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(type.title)
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showAddTransaction = true
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add \(type.title.lowercased())")
            }
        }
        .navigationDestination(item: $selectedCategory) { category in
            CategoryTransactionsView(
                type: type,
                category: category,
                interval: interval,
                periodLabel: periodLabel,
                tripID: tripID
            )
        }
        .fullScreenCover(isPresented: $showAddTransaction) {
            AddTransactionView(initialType: type, initialDate: addDate)
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            TypeIcon(type: type, size: AppLayout.heroIcon)

            VStack(spacing: 6) {
                Text(store.display(total))
                    .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                    .foregroundStyle(type == .income ? AppTheme.income : AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())

                Text(headerCaption)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(type.title) \(store.format(total)), \(headerCaption)")
    }

    private var headerCaption: String {
        let count = transactions.count
        let countText = count == 1 ? "1 transaction" : "\(count) transactions"
        return "\(countText) · \(periodLabel)"
    }

    private var categoryList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("By category")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            AppGrouped {
                ForEach(categories, id: \.0) { category, amount, count in
                    Button {
                        selectedCategory = category
                    } label: {
                        categoryRow(category: category, amount: amount, count: count)
                    }
                    .buttonStyle(.plain)
                    .appRowSeparator(visible: category != categories.last?.0, inset: 54)
                }
            }
        }
    }

    private func categoryRow(category: SpendCategory, amount: Double, count: Int) -> some View {
        let ratio = total > 0 ? amount / total : 0
        let countText = count == 1 ? "1 transaction" : "\(count) transactions"

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                CategoryIcon(category: category, size: AppLayout.compactIcon)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category.title)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .lineLimit(1)
                    Text("\(countText) · \(percentString(amount))")
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(store.display(amount))
                    .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .allowsTightening(true)
                    .fixedSize(horizontal: true, vertical: false)
                    .contentTransition(.numericText())

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.7))
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppTheme.track)
                    Capsule()
                        .fill(category.color)
                        .frame(width: max(geo.size.width * ratio, 4))
                }
            }
            .frame(height: AppLayout.bar)
        }
        .padding(.vertical, AppLayout.rowV)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows \(category.title.lowercased()) \(type.title.lowercased())")
    }

    private var emptyState: some View {
        FullPageEmptyState(
            illustration: .transactions,
            title: "No \(type.title.lowercased()) for \(periodLabel.lowercased())",
            subtitle: "Log one to see a breakdown by category.",
            actionTitle: "Add \(type.title.lowercased())",
            action: { showAddTransaction = true },
            fillsBackground: false,
            placement: .scroll
        )
    }

    private func percentString(_ amount: Double) -> String {
        guard total > 0 else { return "0%" }
        let percent = (amount / total) * 100
        if percent > 0, percent < 1 { return "<1%" }
        return "\(Int(percent.rounded()))%"
    }
}

#Preview {
    NavigationStack {
        TypeBreakdownView(type: .expense, month: .now)
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
