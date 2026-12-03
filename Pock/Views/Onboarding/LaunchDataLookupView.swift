//
//  LaunchDataLookupView.swift
//  Pock
//

import SwiftUI

/// Shown before onboarding / Home while the first iCloud restore settles.
struct LaunchDataLookupView: View {
    var body: some View {
        ZStack {
            AppTheme.accent
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppTheme.headerMuted)

                Text("Looking for your data...")
                    .font(.app(size: 20, weight: .semibold, relativeTo: .title3))
                    .foregroundStyle(AppTheme.headerPrimary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 36)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Looking for your data")
        }
    }
}

#Preview {
    LaunchDataLookupView()
}
