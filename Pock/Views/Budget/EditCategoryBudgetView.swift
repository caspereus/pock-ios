//
//  EditCategoryBudgetView.swift
//  Pock
//

import SwiftUI

struct EditCategoryBudgetView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    var lockedCategory: SpendCategory?

    @State private var selectedCategory: SpendCategory?
    @State private var selectedPeriod: BudgetPeriod = .monthly
    @State private var digits = AmountDigits()
    @State private var didLoadAmount = false
    @State private var showUpgrade = false

    init(category: SpendCategory? = nil) {
        lockedCategory = category
        _selectedCategory = State(initialValue: category)
    }

    private var availableCategories: [SpendCategory] {
        if let lockedCategory {
            return [lockedCategory]
        }
        return store.unbudgetedExpenseCategories
    }

    private var category: SpendCategory? {
        lockedCategory ?? selectedCategory
    }

    private var isEditingExisting: Bool {
        guard let category else { return false }
        return store.budgetLimits[category] != nil
    }

    private var canSave: Bool {
        category != nil && digits.value > 0
    }

    var body: some View {
        NavigationStack {
                VStack(spacing: 0) {
                    Group {
                        if let lockedCategory {
                            lockedCategoryHeader(lockedCategory)
                        } else {
                            categoryPicker
                        }
                    }
                    .padding(.top, SheetLayout.header)

                    periodPicker
                        .padding(.top, 14)

                    AmountEntry(
                        digits: $digits,
                        amount: store.format(digits.value),
                        currencyCode: store.currencyCode,
                        label: selectedPeriod.limitLabel,
                        caption: currentLimitCaption
                    ) {
                        Spacer(minLength: 12)
                    }

                    SlideToSave(
                        enabled: canSave,
                        title: isEditingExisting ? "Slide to update" : "Slide to save",
                        onSave: save
                    )
                    .padding(.top, 10)
                }
                .sheetContentPadding()
                .sheetNavigationTitle(titleText)
                .sheetCloseButton { dismiss() }
                .upgradeProSheet($showUpgrade)
                .onAppear(perform: loadAmountIfNeeded)
        }
        .sheetPresentation()
    }

    private var titleText: String {
        if isEditingExisting {
            return "Edit limit"
        }
        if let category {
            return "\(category.title) budget"
        }
        return "New budget"
    }

    private var periodPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Resets")
                .font(.app(size: AppType.subhead, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            AppSegmentedPicker(
                options: Array(BudgetPeriod.allCases),
                selection: $selectedPeriod,
                title: { $0.title },
                label: "Budget period"
            )
        }
    }

    private func lockedCategoryHeader(_ item: SpendCategory) -> some View {
        HStack(spacing: AppLayout.rowIconSpacing) {
            CategoryIcon(category: item, size: AppLayout.compactIcon)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Text(selectedPeriod.limitLabel)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(AppLayout.card)
        .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.app(size: AppType.subhead, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            if availableCategories.isEmpty {
                Text("Every expense category already has a limit.")
                    .font(.app(size: 14))
                    .foregroundStyle(AppTheme.textSecondary)
            } else {
                CategoryChipPicker(
                    categories: availableCategories,
                    selected: selectedCategory,
                    onSelect: { item in
                        selectedCategory = item
                        loadAmount(for: item)
                    }
                )
            }
        }
    }

    private var currentLimitCaption: String? {
        guard let category, let current = store.budgetLimits[category], current.amount > 0 else { return nil }
        return "Now \(store.format(current.amount)) · \(current.period.title.lowercased())"
    }

    private func loadAmountIfNeeded() {
        guard !didLoadAmount else { return }
        didLoadAmount = true
        if let category {
            loadAmount(for: category)
        }
    }

    private func loadAmount(for category: SpendCategory) {
        if let current = store.budgetLimits[category], current.amount > 0 {
            digits.text = AmountDigits.text(from: current.amount)
            selectedPeriod = current.period
        } else {
            digits.clear()
        }
    }

    private func save() {
        guard canSave, let category else { return }
        if !isEditingExisting,
           !proStore.allows(.budgets, used: store.budgetLimits.count, demo: store.isDemoMode) {
            showUpgrade = true
            return
        }
        store.setBudget(for: category, limit: digits.value, period: selectedPeriod)
        dismiss()
    }
}

#Preview {
    EditCategoryBudgetView()
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
