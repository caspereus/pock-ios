//
//  AccountIcon.swift
//  Pock
//

import SwiftUI

struct AccountIconBadge: View {
    let account: Account
    var size: CGFloat = AppLayout.rowIcon

    var body: some View {
        AccountInitialsAvatar(initials: account.initials, size: size)
    }
}

struct AccountInitialsAvatar: View {
    let initials: String
    var size: CGFloat = AppLayout.rowIcon

    var body: some View {
        Text(initials)
            .font(.app(size: size * 0.36, weight: .semibold, design: .rounded))
            .foregroundStyle(AppTheme.accent)
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .frame(width: size, height: size)
            .background(AppTheme.accentSoft, in: RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .accessibilityHidden(true)
    }
}
