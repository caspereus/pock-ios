//
//  SetBudgetsBulkView.swift
//  Pock
//

import SwiftUI

/// Toggle categories on and set each limit + Weekly/Monthly period in one pass.
struct SetBudgetsBulkView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedCategories: Set<SpendCategory> = []
    @State private var limitTexts: [SpendCategory: String] = [:]
    @State private var periods: [SpendCategory: BudgetPeriod] = [:]
    @State private var didLoadDrafts = false
    @State private var showUpgrade = false
    @FocusState private var focusedCategory: SpendCategory?

    private var categories: [SpendCategory] {
        let visible = store.visibleCategories(for: .expense)
        return SpendCategory.defaults(for: .expense).filter {
            visible.contains($0) || store.budgetLimits[$0] != nil
        }
    }

    private var finalLimits: [SpendCategory: CategoryBudget] {
        var limits = store.budgetLimits

        for category in categories {
            if selectedCategories.contains(category),
               let amount = limit(for: category),
               amount > 0 {
                limits[category] = CategoryBudget(
                    amount: amount,
                    period: periods[category] ?? .monthly
                )
            } else {
                limits.removeValue(forKey: category)
            }
        }

        return limits
    }

    private var hasInvalidLimit: Bool {
        selectedCategories.contains { limit(for: $0) == nil || limit(for: $0) == 0 }
    }

    private var canSave: Bool {
        !finalLimits.isEmpty && !hasInvalidLimit
    }

    private var validationMessage: String? {
        if selectedCategories.isEmpty {
            return "Choose at least one category to start."
        }
        if hasInvalidLimit {
            return "Enter a limit for each selected category."
        }
        return nil
    }

    private var sectionTitle: String {
        let count = selectedCategories.count
        return count == 1 ? "1 selected" : "\(count) selected"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    FreeLimitBanner(
                        limit: .budgets,
                        used: finalLimits.count,
                        demo: store.isDemoMode
                    ) {
                        showUpgrade = true
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        AppGroupedSectionLabel(sectionTitle)

                        AppGrouped {
                            ForEach(categories) { category in
                                limitRow(category)
                                    .appRowSeparator(visible: !categories.isLast(category), inset: 56)
                            }
                        }

                        if let validationMessage {
                            Label(validationMessage, systemImage: "exclamationmark.circle.fill")
                                .font(.app(size: AppType.caption, weight: .medium))
                                .foregroundStyle(AppTheme.caution)
                                .padding(.horizontal, 4)
                        }
                    }

                    Text("Turn a category off to remove its limit. Spending history stays intact.")
                        .font(.app(size: AppType.caption, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, AppLayout.screen)
                .padding(.top, AppLayout.screenTop)
                .padding(.bottom, AppLayout.screenBottom)
                .appReadableWidth()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle("Set budgets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
            }
            .sheetCloseButton { dismiss() }
            .onAppear(perform: loadDraftsIfNeeded)
            .upgradeProSheet($showUpgrade)
        }
        .sheetPresentation()
    }

    private func limitRow(_ category: SpendCategory) -> some View {
        let isSelected = selectedCategories.contains(category)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: AppLayout.rowIconSpacing) {
                CategoryIcon(category: category, size: AppLayout.compactIcon)

                Text(category.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Toggle("Include \(category.title)", isOn: selectionBinding(for: category))
                    .labelsHidden()
                    .tint(AppTheme.accent)
                    .accessibilityLabel("Include \(category.title)")
            }

            if isSelected {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(store.currencyCode)
                            .font(.app(size: AppType.caption, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)

                        TextField("0", text: limitTextBinding(for: category))
                            .font(.app(size: AppType.headline, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppTheme.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(store.currencyCode == "IDR" ? .numberPad : .decimalPad)
                            .focused($focusedCategory, equals: category)
                            .accessibilityLabel("\(category.title) limit")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AppTheme.inset, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    AppSegmentedPicker(
                        options: Array(BudgetPeriod.allCases),
                        selection: periodBinding(for: category),
                        title: { $0.title },
                        label: "\(category.title) period"
                    )
                }
                .padding(.leading, AppLayout.compactIcon + AppLayout.rowIconSpacing)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, AppLayout.rowH)
        .accessibilityElement(children: .contain)
    }

    private func selectionBinding(for category: SpendCategory) -> Binding<Bool> {
        Binding(
            get: { selectedCategories.contains(category) },
            set: { isSelected in
                if isSelected {
                    selectedCategories.insert(category)
                    limitTexts[category] = limitTexts[category] ?? ""
                    if periods[category] == nil {
                        periods[category] = .monthly
                    }
                    focusedCategory = category
                } else {
                    selectedCategories.remove(category)
                    if focusedCategory == category {
                        focusedCategory = nil
                    }
                }
            }
        )
    }

    private func limitTextBinding(for category: SpendCategory) -> Binding<String> {
        Binding(
            get: { limitTexts[category] ?? "" },
            set: { limitTexts[category] = AmountInputText.sanitize($0, currencyCode: store.currencyCode) }
        )
    }

    private func periodBinding(for category: SpendCategory) -> Binding<BudgetPeriod> {
        Binding(
            get: { periods[category] ?? .monthly },
            set: { periods[category] = $0 }
        )
    }

    private func limit(for category: SpendCategory) -> Double? {
        AmountInputText.parse(limitTexts[category, default: ""], currencyCode: store.currencyCode)
    }

    private func loadDraftsIfNeeded() {
        guard !didLoadDrafts else { return }
        didLoadDrafts = true

        selectedCategories = Set(store.budgetLimits.keys)
        var drafts: [SpendCategory: String] = [:]
        var draftPeriods: [SpendCategory: BudgetPeriod] = [:]
        for (category, budget) in store.budgetLimits {
            drafts[category] = AmountInputText.display(from: budget.amount, currencyCode: store.currencyCode)
            draftPeriods[category] = budget.period
        }
        limitTexts = drafts
        periods = draftPeriods
    }

    private func save() {
        guard canSave else { return }

        let limits = finalLimits
        guard proStore.allows(.budgets, used: limits.count - 1, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }

        store.setBudgets(limits)
        dismiss()
    }
}

#Preview {
    SetBudgetsBulkView()
        .environment(TransactionStore())
        .preferredColorScheme(.light)
}
