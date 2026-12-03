//
//  CategoryIcon.swift
//  Pock
//

import SwiftUI

struct CategoryIcon: View {
    let category: SpendCategory
    var size: CGFloat = AppLayout.rowIcon

    var body: some View {
        Image(category.imageName)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
