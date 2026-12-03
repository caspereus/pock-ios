//
//  RecapStoryProgressView.swift
//  Pock
//

import SwiftUI

struct RecapStoryProgressView: View {
    let count: Int
    let currentIndex: Int
    let progress: CGFloat

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                GeometryReader { geo in
                    Capsule()
                        .fill(Color.white.opacity(0.28))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(Color.white)
                                .frame(width: fillWidth(for: index, in: geo.size.width))
                        }
                }
                .frame(height: 2.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.string("Story progress"))
        .accessibilityValue(L10n.string("\(currentIndex + 1) of \(count)"))
    }

    private func fillWidth(for index: Int, in total: CGFloat) -> CGFloat {
        if index < currentIndex { return total }
        if index > currentIndex { return 0 }
        return total * min(max(progress, 0), 1)
    }
}
