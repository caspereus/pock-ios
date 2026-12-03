//
//  AssetKindIcon.swift
//  Pock
//

import SwiftUI

struct AssetKindIcon: View {
    let kind: AssetKind
    var size: CGFloat = AppLayout.rowIcon

    var body: some View {
        Image(kind.imageName)
            .renderingMode(.original)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
