//
//  CurrencySettingsView.swift
//  Pock
//

import SwiftUI

struct CurrencySettingsView: View {
    @Environment(TransactionStore.self) private var store

    @State private var query = ""
    @FocusState private var isSearchFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var displayedCurrencies: [AppCurrency] {
        if trimmedQuery.isEmpty {
            return pinnedSuggested
        }
        return AppCurrency.search(trimmedQuery)
    }

    private var pinnedSuggested: [AppCurrency] {
        var currencies = AppCurrency.suggested
        let selected = AppCurrency.named(store.currencyCode)
        if currencies.contains(where: { $0.code == selected.code }) == false {
            currencies.insert(selected, at: 0)
        }
        return currencies
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                searchField

                if displayedCurrencies.isEmpty {
                    emptyCard
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(sectionTitle)
                            .font(.app(size: AppType.footnote, weight: .semibold))
                            .foregroundStyle(AppTheme.textSecondary)
                            .padding(.horizontal, 4)

                        AppGrouped {
                            ForEach(displayedCurrencies) { currency in
                                Button {
                                    select(currency)
                                } label: {
                                    row(currency)
                                }
                                .buttonStyle(.plain)
                                .appRowSeparator(
                                    visible: !displayedCurrencies.isLast(currency),
                                    inset: 56
                                )
                            }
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
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .sensoryFeedback(.selection, trigger: store.currencyCode)
        .scrollDismissesKeyboard(.interactively)
    }

    private var sectionTitle: String {
        if trimmedQuery.isEmpty {
            return "Suggested"
        }
        return displayedCurrencies.count == 1
            ? "1 currency"
            : "\(displayedCurrencies.count) currencies"
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            AppIcon(.search)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppTheme.textSecondary)

            TextField("Name or code", text: $query)
                .font(.app(size: 15, weight: .medium))
                .foregroundStyle(AppTheme.textPrimary)
                .focused($isSearchFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                    isSearchFocused = true
                } label: {
                    AppIcon(.circleX)
                        .font(.system(size: 16))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(AppTheme.inputSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var emptyCard: some View {
        FullPageEmptyState(
            title: "No currencies",
            subtitle: "Nothing matches “\(trimmedQuery)”.",
            fillsBackground: false,
            placement: .section
        )
    }

    private func row(_ currency: AppCurrency) -> some View {
        let selected = store.currencyCode == currency.code

        return HStack(spacing: AppLayout.rowIconSpacing) {
            Text(currency.flagEmoji)
                .font(.system(size: 22))
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(currency.name)
                    .font(.app(size: AppType.title, weight: .medium))
                    .foregroundStyle(AppTheme.textPrimary)

                Text(currency.code)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Spacer(minLength: 8)

            if selected {
                AppIcon(.check)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, AppLayout.rowH)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel(currency.name)
        .accessibilityValue(selected ? "\(currency.code), selected" : currency.code)
        .accessibilityHint("Uses this currency for amounts")
    }

    private func select(_ currency: AppCurrency) {
        store.updateCurrency(currency.code)
    }
}

#Preview {
    NavigationStack {
        CurrencySettingsView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
