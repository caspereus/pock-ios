//
//  PockApp.swift
//  Pock
//
//  Created by Aldy on 11/09/26.
//

import SwiftUI

@main
struct PockApp: App {
    @State private var store = TransactionStore.shared
    @State private var appLock = AppLock(
        startsLocked: TransactionStore.shared.lockEnabled
            && TransactionStore.shared.hasCompletedOnboarding
    )
    @State private var proStore = ProStore.shared
    @State private var deepLink = PockDeepLink.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {
        AppTabBarFont.apply(TransactionStore.shared.appFont)
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if showsLock {
                    LockView()
                        .transition(reduceMotion ? .opacity : .lockDismiss)
                        .zIndex(2)
                } else {
                    ContentView()
                        .tint(AppTheme.accent)
                        .onAppear {
                            NotificationManager.shared.configure(store: store)
                            pullPendingOpen()
                        }

                    if showsDataLookup {
                        LaunchDataLookupView()
                            .transition(.opacity)
                            .zIndex(1)
                    } else if !store.hasCompletedOnboarding {
                        OnboardingView()
                            .transition(.opacity)
                            .zIndex(1)
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                handleScenePhase(phase)
            }
            .onReceive(NotificationCenter.default.publisher(for: PockPendingOpen.didQueue)) { _ in
                pullPendingOpen()
            }
            .onOpenURL { url in
                guard url.scheme == PockURL.scheme else { return }
                deepLink.handle(url)
            }
            .environment(store)
            .environment(appLock)
            .environment(\.proStore, proStore)
            .environment(deepLink)
            .environment(NotificationManager.shared)
            .followsAppLanguage(store.language)
            .preferredColorScheme(store.appearance.preferredColorScheme)
            .animation(
                reduceMotion ? .easeOut(duration: 0.16) : .easeOut(duration: 0.38),
                value: store.hasCompletedOnboarding
            )
            .animation(
                reduceMotion ? .easeOut(duration: 0.16) : .easeOut(duration: 0.28),
                value: store.isLaunchCloudResolved
            )
            .animation(.easeInOut(duration: 0.22), value: store.appearance)
            .animation(.easeInOut(duration: 0.22), value: store.appFont)
            .animation(
                reduceMotion || showsLock ? nil : AppLock.unlockAnimation,
                value: showsLock
            )
            .task {
                await proStore.start()
            }
        }
    }

    private var showsDataLookup: Bool {
        !store.hasCompletedOnboarding && !store.isLaunchCloudResolved
    }

    private var showsLock: Bool {
        store.lockEnabled
            && store.hasCompletedOnboarding
            && appLock.isLocked
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            pullPendingOpen()
            Task {
                await NotificationManager.shared.refreshPermission()
                await store.refreshOnForeground()
                await proStore.refreshOnForeground()
            }
        case .background:
            if store.lockEnabled, store.hasCompletedOnboarding {
                appLock.lock()
            }
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    private func pullPendingOpen() {
        deepLink.pullPending()
    }
}

private struct LockDismissModifier: ViewModifier {
    var progress: CGFloat

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .scaleEffect(1 + 0.045 * progress)
            .opacity(1 - progress)
            .blur(radius: 10 * progress)
    }
}

private extension AnyTransition {
    static var lockDismiss: AnyTransition {
        .asymmetric(
            insertion: .opacity,
            removal: .modifier(
                active: LockDismissModifier(progress: 1),
                identity: LockDismissModifier(progress: 0)
            )
        )
    }
}
