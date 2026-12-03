//
//  WidgetSync.swift
//  Pock
//

import Foundation
import WidgetKit

extension TransactionStore {
    func syncWidget() {
        // A suspended store holds empty collections, which would otherwise
        // overwrite the last good snapshot and zero out the widget.
        guard !isPersistenceSuspended else { return }
        WidgetSnapshotStore.save(widgetSnapshot())
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.balance)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.budget)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.budgets)
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.month)
    }

    private func widgetSnapshot() -> WidgetSnapshot {
        let calendar = Calendar.current
        let month = calendar.dateInterval(of: .month, for: .now)
            ?? DateInterval(start: calendar.startOfDay(for: .now), duration: 86_400)
        let recent = transactions(in: month)
            .sorted { $0.date > $1.date }
            .prefix(3)
            .map { item -> WidgetTransaction in
                let rgb = item.category.rgb
                return WidgetTransaction(
                    id: item.id,
                    title: item.title,
                    amount: item.amount,
                    isIncome: item.type == .income,
                    categoryTitle: item.category.title,
                    categoryRed: rgb.0,
                    categoryGreen: rgb.1,
                    categoryBlue: rgb.2,
                    date: item.date
                )
            }

        var activityByDay: [Int: WidgetMonthDay] = [:]
        for item in transactions(in: month) {
            let day = calendar.component(.day, from: item.date)
            var activity = activityByDay[day] ?? WidgetMonthDay(
                day: day,
                hasSpending: false,
                hasIncome: false
            )
            if item.countsAsSpending {
                activity.hasSpending = true
            } else if item.type == .income {
                activity.hasIncome = true
            }
            activityByDay[day] = activity
        }

        let now = Date.now
        let widgetPeriod: BudgetPeriod = hasBudgets(for: .monthly) ? .monthly : .weekly
        let budgets = budgetEnvelopes(for: widgetPeriod, around: now)
            .prefix(3)
            .map { envelope -> WidgetBudget in
                let rgb = envelope.category.rgb
                return WidgetBudget(
                    categoryRaw: envelope.category.rawValue,
                    categoryTitle: envelope.category.title,
                    categoryRed: rgb.0,
                    categoryGreen: rgb.1,
                    categoryBlue: rgb.2,
                    limit: envelope.limit,
                    spent: envelope.spent
                )
            }

        return WidgetSnapshot(
            currencyCode: currencyCode,
            monthStart: month.start,
            monthBalance: balance(in: month),
            monthIncome: totalIncome(in: month),
            monthExpense: totalExpense(in: month),
            budgetLimit: totalBudgetLimit(for: widgetPeriod),
            budgetSpent: totalBudgetSpent(for: widgetPeriod, around: now),
            recent: Array(recent),
            updatedAt: .now,
            trip: nil,
            budgets: Array(budgets),
            monthDays: activityByDay.values.sorted { $0.day < $1.day }
        )
    }
}
