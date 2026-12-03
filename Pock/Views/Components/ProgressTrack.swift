//
//  ProgressTrack.swift
//  Pock
//

import SwiftUI

struct ProgressTrack: View {
    var progress: Double
    var color: Color
    var height: CGFloat = AppLayout.bar
    var trackColor: Color = AppTheme.track
    var overflowColor: Color = AppTheme.expense

    var body: some View {
        GeometryReader { geometry in
            let value = max(progress, 0)
            let width = geometry.size.width
            let limitWidth = width / max(value, 1)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)

                if value > 1 {
                    Capsule()
                        .fill(color)

                    Rectangle()
                        .fill(overflowColor)
                        .frame(width: width - limitWidth)
                        .offset(x: limitWidth)

                    Rectangle()
                        .fill(AppTheme.background)
                        .frame(width: 2)
                        .offset(x: limitWidth - 1)
                } else if value > 0 {
                    Capsule()
                        .fill(color.gradient)
                        .frame(width: max(width * value, min(height, width)))
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
