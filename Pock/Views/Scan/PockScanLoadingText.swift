//
//  PockScanLoadingText.swift
//  Pock
//

import SwiftUI

/// A calm, scan-only activity label. It starts immediately and is removed with the
/// processing view, so it never continues after a scan has finished.
struct PockScanLoadingText: View {
    private static let verbs = [
        "Deciphering…",
        "Processing…",
        "Inferring…",
        "Crunching…",
    ]

    private let rotationInterval: UInt64 = 1_600_000_000
    private let transitionDuration = 0.24

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var verbIndex = 0

    var body: some View {
        // Keep a stable width so shorter verbs don't slide off-center while rotating.
        ZStack {
            ForEach(Self.verbs, id: \.self) { verb in
                Text(verb)
                    .font(.app(size: AppType.title, weight: .semibold))
                    .hidden()
                    .accessibilityHidden(true)
            }

            Text(Self.verbs[verbIndex])
                .font(.app(size: AppType.title, weight: .semibold))
                .foregroundStyle(AppTheme.textPrimary)
                .contentTransition(.opacity)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: transitionDuration),
                    value: verbIndex
                )
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .task(id: reduceMotion) {
            reset()
            guard !reduceMotion else { return }

            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: rotationInterval)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }

                withAnimation(.easeInOut(duration: transitionDuration)) {
                    verbIndex = (verbIndex + 1) % Self.verbs.count
                }
            }
        }
        .onDisappear(perform: reset)
        .accessibilityHidden(true)
    }

    private func reset() {
        verbIndex = 0
    }
}

/// The Pock Scan grid artwork, with a quiet pulse while work is in progress.
struct PockScanLoadingIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    var body: some View {
        Image("shortcut-scan")
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: 88, height: 88)
            .scaleEffect(reduceMotion || !isPulsing ? 1 : 1.04, anchor: .center)
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
                value: isPulsing
            )
            .task(id: reduceMotion) {
                isPulsing = false
                guard !reduceMotion else { return }
                isPulsing = true
            }
            .onDisappear { isPulsing = false }
            .accessibilityHidden(true)
    }
}
