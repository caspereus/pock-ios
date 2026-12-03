//
//  HistoryFiltersSheet.swift
//  Pock
//

import SwiftUI

/// Single History filter surface: Date, Type, and Category with one Apply.
struct HistoryFiltersSheet: View {
    @Binding var period: HistoryDatePeriod
    @Binding var customRange: HistoryDateRange?
    @Binding var typeFilter: Set<TransactionType>
    @Binding var categoryFilter: Set<SpendCategory>
    var suggestedRange: HistoryDateRange
    var categoryOptions: (Set<TransactionType>) -> [SpendCategory]

    @Environment(\.dismiss) private var dismiss
    @State private var draftPeriod: HistoryDatePeriod = .monthly
    @State private var draftRange: HistoryDateRange?
    @State private var draftTypes: Set<TransactionType> = []
    @State private var draftCategories: Set<SpendCategory> = []

    private var draftCategoryOptions: [SpendCategory] {
        categoryOptions(draftTypes)
    }

    private var canApply: Bool {
        if draftPeriod != period { return true }
        if draftPeriod == .custom,
           draftRange?.normalized() != customRange?.normalized() {
            return true
        }
        if draftTypes != typeFilter { return true }
        if draftCategories != categoryFilter { return true }
        return false
    }

    private var canReset: Bool {
        draftPeriod != .monthly
            || draftRange != nil
            || !draftTypes.isEmpty
            || !draftCategories.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
                .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: AppLayout.detailSection) {
                    dateSection
                    typeSection
                    categorySection
                }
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
        .sheetPresentation(.form)
        .onAppear {
            draftPeriod = period
            draftRange = customRange
            draftTypes = typeFilter
            draftCategories = categoryFilter
        }
        .onChange(of: draftTypes) { _, newValue in
            let allowed = Set(categoryOptions(newValue))
            draftCategories = draftCategories.filter { allowed.contains($0) }
        }
        .sensoryFeedback(.selection, trigger: draftPeriod)
        .sensoryFeedback(.selection, trigger: draftRange)
        .sensoryFeedback(.selection, trigger: draftTypes)
        .sensoryFeedback(.selection, trigger: draftCategories)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Filter")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)

            Button {
                resetDraft()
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
            .accessibilityLabel("Reset all filters")
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppGroupedSectionLabel("Date")
            HistoryDateFilterContent(
                draftPeriod: $draftPeriod,
                draftRange: $draftRange,
                suggestedRange: suggestedRange
            )
        }
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppGroupedSectionLabel("Type")
            HistoryMultiSelectGroup(
                items: Array(TransactionType.allCases),
                selection: $draftTypes,
                titleForItem: \.title,
                icon: { TypeIcon(type: $0, size: AppLayout.rowIcon) }
            )
        }
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            AppGroupedSectionLabel("Category")
            HistoryMultiSelectGroup(
                items: draftCategoryOptions,
                selection: $draftCategories,
                titleForItem: \.title,
                icon: { CategoryIcon(category: $0, size: AppLayout.rowIcon) }
            )
        }
    }

    private func resetDraft() {
        draftPeriod = .monthly
        draftRange = nil
        draftTypes = []
        draftCategories = []
    }

    private func applyDraft() {
        period = draftPeriod
        if draftPeriod == .custom {
            customRange = (draftRange ?? suggestedRange).normalized()
        } else {
            customRange = nil
        }
        typeFilter = draftTypes
        categoryFilter = draftCategories
    }
}

/// Multi-select checkbox group for History filter dimensions.
struct HistoryMultiSelectGroup<Item: Identifiable & Hashable, Icon: View>: View {
    let items: [Item]
    @Binding var selection: Set<Item>
    var titleForItem: (Item) -> String
    @ViewBuilder var icon: (Item) -> Icon

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                row(item)
                    .appRowSeparator(visible: !items.isLast(item))
            }
        }
        .appGrouped()
    }

    private func row(_ item: Item) -> some View {
        let isOn = selection.contains(item)

        return Button {
            if isOn {
                selection.remove(item)
            } else {
                selection.insert(item)
            }
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                icon(item)
                Text(titleForItem(item))
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HistoryFilterCheckbox(isOn: isOn)
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityLabel(titleForItem(item))
        .accessibilityValue(isOn ? "Selected" : "Not selected")
    }
}

/// Removable chip summarizing an applied History filter.
struct HistoryActiveFilterChip: View {
    let title: String
    var onTap: (() -> Void)? = nil
    var onClear: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Button {
                onTap?()
            } label: {
                Text(title)
                    .font(.app(size: AppType.caption, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .disabled(onTap == nil)
            .accessibilityLabel(title)
            .accessibilityHint(onTap == nil ? "" : "Opens filters")

            Button(action: onClear) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear \(title)")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(height: 32)
        .background(AppTheme.accent.opacity(0.14), in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(AppTheme.accent, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
    }
}

#Preview("History filters") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            HistoryFiltersSheet(
                period: .constant(.monthly),
                customRange: .constant(nil),
                typeFilter: .constant([]),
                categoryFilter: .constant([]),
                suggestedRange: HistoryDateRange(
                    start: Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 1)) ?? .now,
                    end: .now
                ),
                categoryOptions: { types in
                    let resolved = types.isEmpty
                        ? Array(TransactionType.allCases)
                        : TransactionType.allCases.filter { types.contains($0) }
                    var seen = Set<SpendCategory>()
                    var ordered: [SpendCategory] = []
                    for type in resolved {
                        for category in SpendCategory.defaults(for: type) where seen.insert(category).inserted {
                            ordered.append(category)
                        }
                    }
                    return ordered
                }
            )
        }
        .preferredColorScheme(.light)
}

struct HistoryFilterCheckbox: View {
    var isOn: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(isOn ? AppTheme.accent : AppTheme.divider, lineWidth: 1.5)
                .background {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isOn ? AppTheme.accent : Color.clear)
                }

            if isOn {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(AppTheme.onAccent)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}
