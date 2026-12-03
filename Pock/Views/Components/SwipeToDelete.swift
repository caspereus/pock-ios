//
//  SwipeToDelete.swift
//  Pock
//

import SwiftUI

struct SwipeToDelete<Content: View>: View {
    var onDelete: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                content()
                    .containerRelativeFrame(.horizontal)

                Button(role: .destructive, action: onDelete) {
                    AppIcon(.trash)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(AppTheme.expense)
                }
                .buttonStyle(.plain)
                .frame(width: 72)
                .accessibilityLabel("Delete")
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }
}
