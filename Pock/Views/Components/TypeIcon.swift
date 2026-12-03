//
//  TypeIcon.swift
//  Pock
//

import SwiftUI

struct TypeIcon: View {
    let type: TransactionType
    var size: CGFloat = AppLayout.rowIcon

    var body: some View {
        Image(type.imageName)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
