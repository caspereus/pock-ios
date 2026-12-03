//
//  GoalKindIcon.swift
//  Pock
//

import SwiftUI

struct GoalKindIcon: View {
    let kind: GoalKind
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
