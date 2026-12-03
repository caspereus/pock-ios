//
//  AppRowIconBadge.swift
//  Pock
//

import SwiftUI

/// Accent circle + Tabler icon used as a leading icon in grouped option rows.
struct AppRowIconBadge: View {
    let icon: AppIconName
    var color: Color = AppTheme.accent
    var size: CGFloat = 32
    var symbolSize: CGFloat = 15

    var body: some View {
        AppIcon(icon, size: symbolSize)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: Circle())
            .accessibilityHidden(true)
    }
}
