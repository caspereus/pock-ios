//
//  AppTabBar.swift
//  Pock
//

import SwiftUI

extension View {
    func hidesSystemTabBar() -> some View {
        toolbarVisibility(.hidden, for: .tabBar)
    }
}
