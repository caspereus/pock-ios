//
//  AppHeaderStatusCapsule.swift
//  Pock
//

import SwiftUI

/// Small status pill for colored header / pro surfaces (e.g. “Active”).
struct AppHeaderStatusCapsule: View {
    var title: LocalizedStringKey = "Active"

    var body: some View {
        Text(title)
            .font(.app(size: AppType.subhead, weight: .semibold))
            .foregroundStyle(AppTheme.headerPrimary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(AppTheme.headerControlFill, in: Capsule())
    }
}
