//
//  ContentView.swift
//  Pock
//
//  Created by Aldy on 11/09/26.
//

import SwiftUI

struct ContentView: View {
    @Environment(TransactionStore.self) private var store
    @Environment(PockDeepLink.self) private var deepLink
    @Environment(AppLock.self) private var appLock
    @Environment(\.proStore) private var proStore
    @State private var tabRouter = AppTabRouter()
    @State private var showScan = false
    @State private var showDemoExpiredAlert = false
    @State private var didOfferStorageRecovery = false

    var body: some View {
        let themeTint = proStore.headerStyle.themeTint

        TabView(selection: tabSelection) {
            Tab(AppTab.home.title, image: AppTab.home.imageName, value: AppTab.home) {
                HomeView()
                    .tint(themeTint)
            }

            Tab(AppTab.history.title, image: AppTab.history.imageName, value: AppTab.history) {
                MonthTransactionsView()
                    .tint(themeTint)
            }

            Tab(AppTab.add.title, image: AppTab.add.imageName, value: AppTab.add) {
                Color.clear
                    .accessibilityHidden(true)
            }

            Tab(AppTab.insight.title, image: AppTab.insight.imageName, value: AppTab.insight) {
                InsightView()
                    .tint(themeTint)
            }

            Tab(AppTab.settings.title, image: AppTab.settings.imageName, value: AppTab.settings) {
                NavigationStack {
                    SettingsView()
                        .tint(themeTint)
                }
            }
        }
        .tint(themeTint)
        .preferredColorScheme(store.appearance.preferredColorScheme)
        .tabViewStyle(.tabBarOnly)
        .environment(tabRouter)
        .fullScreenCover(item: transactionAddSheet) { _ in
            AddTransactionView()
                .tint(AppTheme.accent)
        }
        .sheet(isPresented: $showScan) {
            ScanTransactionsView()
                .tint(AppTheme.accent)
        }
        .storageRecoverySheet(isPresented: Binding(
            get: { tabRouter.showStorageRecovery },
            set: { tabRouter.showStorageRecovery = $0 }
        ))
        .alert(
            "Demo preview ended",
            isPresented: $showDemoExpiredAlert
        ) {
            Button("OK", role: .cancel) {
                store.acknowledgeDemoExpiration()
            }
        } message: {
            Text("Sample data was removed. Your previous records are back.")
        }
        .onChange(of: store.demoDidExpire) { _, expired in
            if expired { showDemoExpiredAlert = true }
        }
        .onChange(of: store.isPersistenceSuspended) { _, suspended in
            if suspended {
                didOfferStorageRecovery = false
                presentStorageRecoveryIfUnlocked()
            } else {
                didOfferStorageRecovery = false
                tabRouter.showStorageRecovery = false
            }
        }
        .onChange(of: appLock.isLocked) { _, locked in
            if !locked {
                presentStorageRecoveryIfUnlocked()
            }
        }
        .sensoryFeedback(.impact(flexibility: .solid, intensity: 0.7), trigger: tabRouter.addSheet)
        .onAppear {
            NotificationManager.shared.configure(store: store)
            store.enforceDemoLimit()
            if store.demoDidExpire { showDemoExpiredAlert = true }
            presentStorageRecoveryIfUnlocked()
            NotificationManager.shared.onOpen = { destination in
                tabRouter.selectedTab = .home
                tabRouter.pendingRoute = destination.route
            }
            consumeDeepLink()
        }
        .onChange(of: deepLink.destination) { _, _ in
            consumeDeepLink()
        }
        .onChange(of: tabRouter.pendingRoute) { _, route in
            guard let route else { return }
            switch route {
            case .add:
                tabRouter.selectedTab = .home
                tabRouter.addSheet = .transaction
                tabRouter.pendingRoute = nil
            case .budget:
                tabRouter.selectedTab = .home
            case .notifications, .goal, .recurring, .trip, .trips:
                tabRouter.selectedTab = .home
            }
        }
    }

    private func consumeDeepLink() {
        guard let destination = deepLink.consume() else { return }
        tabRouter.selectedTab = .home
        switch destination {
        case .add:
            tabRouter.addSheet = .transaction
        case .scan:
            showScan = true
        }
    }

    private func presentStorageRecoveryIfUnlocked() {
        guard store.isPersistenceSuspended, !appLock.isLocked else { return }
        guard !didOfferStorageRecovery else { return }
        didOfferStorageRecovery = true
        tabRouter.showStorageRecovery = true
    }

    private var tabSelection: Binding<AppTab> {
        Binding(
            get: { tabRouter.selectedTab },
            set: { newValue in
                if newValue == .add {
                    tabRouter.addSheet = .transaction
                    return
                }
                tabRouter.selectedTab = newValue
            }
        )
    }

    private var transactionAddSheet: Binding<AppAddSheet?> {
        Binding(
            get: { tabRouter.addSheet == .transaction ? .transaction : nil },
            set: { tabRouter.addSheet = $0 }
        )
    }
}

#Preview {
    ContentView()
        .environment(TransactionStore())
        .environment(PockDeepLink.shared)
        .environment(AppLock(startsLocked: false))
        .environment(NotificationManager.shared)
        .environment(\.proStore, ProStore.shared)
        .preferredColorScheme(.light)
}
