//
//  AccountPickerSheet.swift
//  Pock
//

import SwiftUI

struct AccountPickerSheet: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let title: String
    @Binding var selection: UUID?
    var excludes: Set<UUID> = []

    private var accounts: [Account] {
        store.sortedAccounts.filter { !excludes.contains($0.id) }
    }

    private var style: AppSheetStyle {
        accounts.count <= 5 ? .compactPicker : .picker
    }

    var body: some View {
        AppBottomSheet(title: title, style: style) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(accounts.enumerated()), id: \.element.id) { _, account in
                        accountRow(account)
                            .appRowSeparator(visible: true)
                    }

                    Button {
                        selection = nil
                        dismiss()
                    } label: {
                        HStack {
                            Text("Not selected")
                                .font(.app(size: AppType.headline, weight: .semibold))
                                .foregroundStyle(AppTheme.textSecondary)
                            Spacer()
                            if selection == nil {
                                AppIcon(.check)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(AppTheme.accent)
                            }
                        }
                        .appRow()
                    }
                    .buttonStyle(.plain)
                }
                .appGrouped()
                .padding(.horizontal, SheetLayout.horizontal)
                .padding(.top, SheetLayout.header)
            }
        }
    }

    private func accountRow(_ account: Account) -> some View {
        Button {
            selection = account.id
            dismiss()
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                AccountIconBadge(account: account, size: AppLayout.rowIcon)
                VStack(alignment: .leading, spacing: 1) {
                    Text(account.displayName)
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(store.display(account.balance))
                        .font(.app(size: AppType.subhead, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .privacySensitive()
                }
                Spacer()
                if selection == account.id {
                    AppIcon(.check)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(AppTheme.accent)
                }
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
