//
//  CategoryManagerView.swift
//  Pock
//

import SwiftUI

struct CategoryManagerView: View {
    @Environment(TransactionStore.self) private var store

    @State private var type: TransactionType = .expense

    private var catalog: [SpendCategory] {
        SpendCategory.defaults(for: type)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TransactionTypePicker(selection: $type)

                VStack(alignment: .leading, spacing: 8) {
                    Text(sectionTitle)
                        .font(.app(size: AppType.footnote, weight: .semibold))
                        .foregroundStyle(AppTheme.textSecondary)
                        .padding(.horizontal, 4)

                    AppGrouped {
                        ForEach(catalog) { category in
                            categoryRow(category)
                                .appRowSeparator(visible: !catalog.isLast(category), inset: 56)
                        }
                    }
                }
            }
            .padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .sensoryFeedback(.selection, trigger: type)
    }

    private var sectionTitle: String {
        let visible = store.visibleCategories(for: type).count
        return "\(visible) of \(catalog.count) visible"
    }

    private func categoryRow(_ category: SpendCategory) -> some View {
        let visible = store.isCategoryVisible(category, for: type)
        let isLastVisible = visible && store.visibleCategories(for: type).count == 1

        return HStack(spacing: AppLayout.rowIconSpacing) {
            CategoryIcon(category: category, size: AppLayout.compactIcon)

            Text(category.title)
                .font(.app(size: AppType.title, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)

            Spacer(minLength: 8)

            Toggle(
                "",
                isOn: Binding(
                    get: { store.isCategoryVisible(category, for: type) },
                    set: { store.setCategoryVisible(category, $0, for: type) }
                )
            )
            .labelsHidden()
            .tint(AppTheme.accent)
            .disabled(isLastVisible)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(category.title)
        .accessibilityValue(visible ? "Visible" : "Hidden")
        .accessibilityHint(isLastVisible ? "At least one category must stay visible" : "")
    }
}

#Preview {
    NavigationStack {
        CategoryManagerView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
