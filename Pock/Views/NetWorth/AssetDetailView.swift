//
//  AssetDetailView.swift
//  Pock
//

import SwiftUI

struct AssetDetailView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let assetID: UUID

    @State private var showEdit = false
    @State private var showDeleteConfirm = false

    private var asset: NetWorthAsset? {
        store.asset(id: assetID)
    }

    var body: some View {
        Group {
            if let asset {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        header(asset)
                        metrics(asset)
                        details(asset)
                        AppDestructiveActionButton("Delete asset") {
                            showDeleteConfirm = true
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.screenTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
            } else {
                FullPageEmptyState(icon: .tray, title: "Asset not found")
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(asset?.name ?? "Asset")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { showEdit = true }
                    .disabled(asset == nil)
            }
        }
        .fullScreenCover(isPresented: $showEdit) {
            if let asset {
                AddAssetView(asset: asset)
            }
        }
        .deleteConfirmSheet(
            "Delete this asset?",
            isPresented: $showDeleteConfirm,
            message: asset.map {
                removedItemMessage(title: $0.name, amount: store.display($0.currentValue))
            }
        ) {
            if let asset {
                store.deleteAsset(asset)
                dismiss()
            }
        }
    }

    private func header(_ asset: NetWorthAsset) -> some View {
        VStack(spacing: 10) {
            AssetKindIcon(kind: asset.kind, size: 72)

            Text(asset.kind.title)
                .font(.app(size: AppType.subhead, weight: .medium))
                .foregroundStyle(AppTheme.textSecondary)

            Text(store.display(asset.currentValue))
                .font(.app(size: AppType.hero, weight: .bold, design: .rounded))
                .foregroundStyle(asset.kind.isLiability ? AppTheme.expense : AppTheme.textPrimary)
                .contentTransition(.numericText())
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            if let share = shareCaption(for: asset) {
                Text(share)
                    .font(.app(size: AppType.subhead, weight: .medium))
                    .foregroundStyle(AppTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
    }

    private func shareCaption(for asset: NetWorthAsset) -> String? {
        if asset.kind.isLiability {
            guard store.totalDebtValue > 0 else { return nil }
            let percent = Int(((asset.currentValue / store.totalDebtValue) * 100).rounded())
            return "\(percent)% of debts"
        }
        guard store.totalAssetValue > 0 else { return nil }
        let percent = Int(((asset.currentValue / store.totalAssetValue) * 100).rounded())
        return "\(percent)% of assets"
    }

    private func metrics(_ asset: NetWorthAsset) -> some View {
        Group {
            if asset.kind.usesUnits {
                AppMetricGroup {
                    AppMetricRow(title: asset.kind.quantityLabel, value: store.formatQuantity(asset.quantity))
                    AppMetricDivider()
                    AppMetricRow(title: "Price", value: store.display(asset.pricePerUnit))
                    AppMetricDivider()
                    AppMetricRow(
                        title: asset.kind.isLiability ? "Owed" : "Value",
                        value: store.display(asset.currentValue)
                    )
                }
            } else {
                AppMetricGroup {
                    AppMetricRow(title: "Type", value: asset.kind.title)
                    AppMetricDivider()
                    AppMetricRow(
                        title: asset.kind.isLiability ? "Owed" : "Value",
                        value: store.display(asset.currentValue)
                    )
                }
            }
        }
    }

    private func details(_ asset: NetWorthAsset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Details")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            AppMetricGroup {
                AppMetricRow(
                    title: "Updated",
                    value: asset.updatedAt.formatted(.dateTime.month(.abbreviated).day().year())
                )
                AppMetricDivider()
                AppMetricRow(
                    title: "Added",
                    value: asset.createdAt.formatted(.dateTime.month(.abbreviated).day().year())
                )
                if asset.kind.usesUnits {
                    AppMetricDivider()
                    AppMetricRow(
                        title: "Holdings",
                        value: "\(store.formatQuantity(asset.quantity)) × \(store.display(asset.pricePerUnit))"
                    )
                }
            }
        }
    }

}

#Preview {
    NavigationStack {
        AssetDetailView(assetID: UUID())
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
