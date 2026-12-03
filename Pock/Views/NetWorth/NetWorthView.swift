//
//  NetWorthView.swift
//  Pock
//

import SwiftUI

enum NetWorthFilter: String, CaseIterable, Identifiable {
    case all
    case assets
    case debts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All"
        case .assets: "Assets"
        case .debts: "Debts"
        }
    }
}

private struct KindSlice: Identifiable {
    let kind: AssetKind
    let amount: Double
    var id: AssetKind { kind }
}

struct NetWorthView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(\.proStore) private var proStore

    @State private var listFilter: NetWorthFilter = .all
    @State private var selectedKind: AssetKind?
    @State private var showAddAsset = false
    @State private var showUpgrade = false
    @State private var addPrefill: AddAssetPrefill?
    @State private var assetPendingDelete: NetWorthAsset?
    @State private var showDeleteConfirm = false

    private var displayedAssets: [NetWorthAsset] {
        let base: [NetWorthAsset]
        switch listFilter {
        case .all: base = store.assets.sorted { $0.currentValue > $1.currentValue }
        case .assets: base = store.holdings
        case .debts: base = store.debts
        }
        guard let selectedKind else { return base }
        return base.filter { $0.kind == selectedKind }
    }

    private func groupedAssets(from assets: [NetWorthAsset]) -> [(AssetKind, [NetWorthAsset])] {
        var buckets: [AssetKind: [NetWorthAsset]] = [:]
        buckets.reserveCapacity(AssetKind.allCases.count)
        for asset in assets {
            buckets[asset.kind, default: []].append(asset)
        }
        return AssetKind.allCases.compactMap { kind in
            guard let items = buckets[kind], !items.isEmpty else { return nil }
            return (kind, items)
        }
    }

    private var allocationSlices: [KindSlice] {
        store.assetsByKind().map { KindSlice(kind: $0.0, amount: $0.1) }
    }

    private var hasCashAsset: Bool {
        store.assets.contains { $0.kind == .cash }
    }

    var body: some View {
        Group {
            if store.assets.isEmpty && store.accounts.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppLayout.section) {
                        if shouldOfferCashFromBalance {
                            cashBalanceBanner
                        }
                        addAccountsBanner
                        FullPageEmptyState(
                            icon: .buildingBank,
                            illustration: .netWorth,
                            title: "No assets yet",
                            fillsBackground: false,
                            placement: .scroll
                        )
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: AppLayout.section) {
                        FreeLimitBanner(
                            limit: .assets,
                            used: store.assets.count,
                            demo: store.isDemoMode
                        ) {
                            showUpgrade = true
                        }

                        if shouldOfferCashFromBalance {
                            cashBalanceBanner
                        }
                        if store.netWorthAccounts.isEmpty {
                            addAccountsBanner
                        } else {
                            accountsNetWorthRow
                        }
                        if !store.assets.isEmpty || !store.accounts.isEmpty {
                            NetWorthHistoryChart()
                        }
                        if store.totalAssetValue > 0 || store.totalDebtValue > 0 {
                            breakdownSection
                        }
                        if !store.assets.isEmpty {
                            listSection
                        }
                    }
                    .padding(.horizontal, AppLayout.screen)
                    .padding(.top, AppLayout.pageContentTop)
                    .padding(.bottom, AppLayout.screenBottom)
                    .appReadableWidth()
                }
                .background(AppTheme.background.ignoresSafeArea())
            }
        }
        .navigationTitle("Net worth")
        .navigationBarTitleDisplayMode(.inline)
        .hidesSystemTabBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    requestAddAsset()
                } label: {
                    Label { Text("Add") } icon: { AppIcon(.plus) }
                }
                .tint(AppTheme.textPrimary)
                .accessibilityLabel("Add asset")
            }
        }
        .fullScreenCover(isPresented: $showAddAsset) {
            AddAssetView(
                prefillKind: addPrefill?.kind,
                prefillName: addPrefill?.name,
                prefillValue: addPrefill?.value
            )
            .onDisappear { addPrefill = nil }
        }
        .upgradeProSheet($showUpgrade)
        .deleteConfirmSheet(
            "Delete this asset?",
            isPresented: $showDeleteConfirm,
            message: assetPendingDelete.map {
                removedItemMessage(title: $0.name, amount: store.display($0.currentValue))
            }
        ) {
            deletePendingAsset()
        }
        .onChange(of: store.assets) { _, assets in
            if let selectedKind, assets.contains(where: { $0.kind == selectedKind }) == false {
                self.selectedKind = nil
            }
        }
        .sensoryFeedback(.selection, trigger: listFilter)
        .sensoryFeedback(.selection, trigger: selectedKind)
    }

    private var breakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Breakdown")
                .font(.app(size: AppType.title, weight: .bold))
                .foregroundStyle(AppTheme.textPrimary)

            HStack(spacing: 10) {
                breakdownTile(
                    title: "Assets",
                    amount: store.display(store.totalAssetValue),
                    share: balanceShare(store.totalAssetValue),
                    tint: AppTheme.income,
                    filter: .assets
                )
                breakdownTile(
                    title: "Debts",
                    amount: store.display(store.totalDebtValue),
                    share: balanceShare(store.totalDebtValue),
                    tint: AppTheme.expense,
                    filter: .debts
                )
            }

            if !allocationSlices.isEmpty {
                allocationBar

                VStack(spacing: 0) {
                    ForEach(Array(allocationSlices.enumerated()), id: \.element.id) { index, slice in
                        allocationRow(slice)
                            .appRowSeparator(visible: index < allocationSlices.count - 1)
                    }
                }
                .appGrouped()
            }
        }
    }

    private func balanceShare(_ amount: Double) -> String? {
        let total = store.totalAssetValue + store.totalDebtValue
        guard store.totalAssetValue > 0, store.totalDebtValue > 0, total > 0 else { return nil }
        return percentString(amount, total: total)
    }

    private func breakdownTile(
        title: String,
        amount: String,
        share: String?,
        tint: Color,
        filter: NetWorthFilter
    ) -> some View {
        let isSelected = listFilter == filter && selectedKind == nil
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                if isSelected {
                    listFilter = .all
                    selectedKind = nil
                } else {
                    listFilter = filter
                    selectedKind = nil
                }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(tint)
                        .frame(width: 7, height: 7)
                    Text(title)
                        .font(.app(size: AppType.headline, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                    Spacer(minLength: 0)
                    if let share {
                        Text(share)
                            .font(.app(size: AppType.footnote, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                }
                AppMoneyText(
                    text: amount,
                    style: .display,
                    privacySensitive: true,
                    minimumScaleFactor: 0.75
                )
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
                    .strokeBorder(isSelected ? tint.opacity(0.55) : .clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Filters holdings to \(title.lowercased())")
    }

    private var allocationBar: some View {
        let holdingsOnly = store.assets.reduce(0.0) { $0 + ($1.kind.isLiability ? 0 : $1.currentValue) }
        let total = max(holdingsOnly, 1)
        let gaps = CGFloat(max(allocationSlices.count - 1, 0)) * 3
        return GeometryReader { geo in
            let usable = max(geo.size.width - gaps, 1)
            HStack(spacing: 3) {
                ForEach(allocationSlices) { slice in
                    let isSelected = selectedKind == nil || selectedKind == slice.kind
                    Capsule()
                        .fill(slice.kind.color.opacity(isSelected ? 1 : 0.35))
                        .frame(width: max(usable * CGFloat(slice.amount / total), 4))
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 8)
        .animation(.snappy(duration: 0.22), value: selectedKind)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Asset allocation")
        .accessibilityValue(
            allocationSlices
                .map { "\($0.kind.title) \(percentString($0.amount, total: holdingsOnly))" }
                .joined(separator: ", ")
        )
    }

    private func allocationRow(_ slice: KindSlice) -> some View {
        let isSelected = selectedKind == slice.kind

        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                if isSelected {
                    selectedKind = nil
                    listFilter = .assets
                } else {
                    selectedKind = slice.kind
                    listFilter = slice.kind.isLiability ? .debts : .assets
                }
            }
        } label: {
            HStack(spacing: 10) {
                Circle()
                    .fill(slice.kind.color)
                    .frame(width: 8, height: 8)

                Text(slice.kind.title)
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)

                Spacer(minLength: 8)

                Text(percentString(slice.amount, total: store.assets.reduce(0) { $0 + ($1.kind.isLiability ? 0 : $1.currentValue) }))
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary)

                Text(store.display(slice.amount))
                    .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .privacySensitive()
            }
            .appRow()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(selectedKind == nil || isSelected ? 1 : 0.45)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Shows \(slice.kind.title.lowercased()) holdings")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func percentString(_ amount: Double, total: Double) -> String {
        guard total > 0 else { return "0%" }
        let percent = (amount / total) * 100
        if percent > 0, percent < 1 { return "<1%" }
        return "\(Int(percent.rounded()))%"
    }

    private var shouldOfferCashFromBalance: Bool {
        store.balance > 0 && !hasCashAsset && store.netWorthAccounts.isEmpty
    }

    private var accountsIllustration: some View {
        Image("shortcut-accounts")
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: AppLayout.rowIcon, height: AppLayout.rowIcon)
            .accessibilityHidden(true)
    }

    private var accountsNetWorthRow: some View {
        NavigationLink {
            AccountsView()
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                accountsIllustration
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accounts")
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(accountsIncludedCaption)
                        .font(.app(size: AppType.footnote, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                }
                Spacer(minLength: 8)
                Text(store.display(store.accountsNetWorthContribution))
                    .font(.app(size: AppType.amount, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.textPrimary)
                    .privacySensitive()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
            }
            .appRow()
            .appOutlined()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows account breakdown")
    }

    private var addAccountsBanner: some View {
        NavigationLink {
            AccountsView()
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                accountsIllustration
                Text("Track accounts")
                    .font(.app(size: AppType.headline, weight: .semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(AppTheme.textSecondary.opacity(0.55))
            }
            .appRow()
            .appOutlined()
        }
        .buttonStyle(.plain)
    }

    private var cashBalanceBanner: some View {
        Button {
            requestAddAsset(AddAssetPrefill(kind: .cash, name: "Tabungan", value: store.balance))
        } label: {
            HStack(spacing: AppLayout.rowIconSpacing) {
                AssetKindIcon(kind: .cash, size: AppLayout.compactIcon)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Include spending balance?")
                        .font(.app(size: AppType.headline, weight: .semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                    Text(store.display(store.balance))
                        .font(.app(size: AppType.footnote, weight: .medium))
                        .foregroundStyle(AppTheme.textSecondary)
                        .privacySensitive()
                }
                Spacer(minLength: 8)
                AppIcon(.plus)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                    .frame(width: 28, height: 28)
                    .background(AppTheme.accentSoft, in: Circle())
            }
            .appRow()
            .appGrouped()
            .overlay {
                RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
                    .strokeBorder(AppTheme.accent.opacity(0.28), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private var listSection: some View {
        let displayed = displayedAssets
        let grouped = groupedAssets(from: displayed)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(listTitle)
                    .font(.app(size: AppType.title, weight: .bold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer(minLength: 8)
                if selectedKind != nil || listFilter != .all {
                    Button("Show all") {
                        withAnimation(.snappy(duration: 0.22)) {
                            selectedKind = nil
                            listFilter = .all
                        }
                    }
                    .font(.app(size: AppType.footnote, weight: .semibold))
                    .foregroundStyle(AppTheme.accent)
                }
            }

            if displayed.isEmpty {
                FullPageEmptyState(
                    title: listFilter == .debts ? "No debts logged." : "No assets in this filter.",
                    fillsBackground: false,
                    placement: .section
                )
            } else {
                VStack(alignment: .leading, spacing: AppLayout.section) {
                    ForEach(grouped, id: \.0) { kind, items in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(kind.title)
                                    .font(.app(size: AppType.footnote, weight: .semibold))
                                    .foregroundStyle(AppTheme.textSecondary)
                                Spacer(minLength: 8)
                                Text(store.display(items.reduce(0) { $0 + $1.currentValue }))
                                    .font(.app(size: AppType.footnote, weight: .semibold, design: .rounded))
                                    .foregroundStyle(kind.isLiability ? AppTheme.expense : AppTheme.textSecondary)
                            }
                            .padding(.horizontal, 4)

                            AppGrouped {
                                ForEach(items) { asset in
                                    SwipeToDelete {
                                        requestDelete(asset)
                                    } content: {
                                        NavigationLink {
                                            AssetDetailView(assetID: asset.id)
                                        } label: {
                                            AssetRow(
                                                asset: asset,
                                                valueText: valueText(for: asset),
                                                subtitle: subtitle(for: asset),
                                                shareText: shareText(for: asset)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .appRowSeparator(visible: !items.isLast(asset))
                                    }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            requestDelete(asset)
                                        } label: {
                                            Label { Text("Delete") } icon: { AppIcon(.trash) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var listTitle: String {
        if let selectedKind {
            return selectedKind.title
        }
        switch listFilter {
        case .all: return "Holdings"
        case .assets: return "Assets"
        case .debts: return "Debts"
        }
    }

    private var accountsIncludedCaption: String {
        let count = store.netWorthAccounts.count
        return count == 1 ? "1 included" : "\(count) included"
    }

    private func subtitle(for asset: NetWorthAsset) -> String {
        if asset.kind.usesUnits {
            let unit = asset.kind == .stock ? "shares" : "units"
            return "\(store.formatQuantity(asset.quantity)) \(unit) · \(store.display(asset.pricePerUnit))"
        }
        return asset.kind.title
    }

    private func valueText(for asset: NetWorthAsset) -> String {
        let value = store.display(asset.currentValue)
        return asset.kind.isLiability ? "−\(value)" : value
    }

    private func shareText(for asset: NetWorthAsset) -> String? {
        let total = asset.kind.isLiability ? store.totalDebtValue : store.totalAssetValue
        guard total > 0 else { return nil }
        return percentString(asset.currentValue, total: total)
    }

    private func requestAddAsset(_ prefill: AddAssetPrefill? = nil) {
        guard proStore.allows(.assets, used: store.assets.count, demo: store.isDemoMode) else {
            showUpgrade = true
            return
        }
        addPrefill = prefill
        showAddAsset = true
    }

    private func requestDelete(_ asset: NetWorthAsset) {
        assetPendingDelete = asset
        showDeleteConfirm = true
    }

    private func deletePendingAsset() {
        guard let asset = assetPendingDelete else { return }
        withAnimation(.snappy(duration: 0.28)) {
            store.deleteAsset(asset)
        }
        assetPendingDelete = nil
    }
}

private struct AddAssetPrefill {
    var kind: AssetKind
    var name: String
    var value: Double
}

#Preview {
    NavigationStack {
        NetWorthView()
    }
    .environment(TransactionStore())
    .preferredColorScheme(.light)
}
