//
//  AppInsightSurface.swift
//  Pock
//

import SwiftUI

extension View {
    /// Elevated insight / summary card: surface fill + optional hairline.
    func appInsightSurface(
        ring: Bool = true,
        cornerRadius: CGFloat = AppLayout.radius
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(AppTheme.surface, in: shape)
            .overlay {
                if ring {
                    shape
                        .strokeBorder(AppTheme.divider, lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
    }

    /// Recessed inset panel often nested inside insight surfaces.
    func appInsetPanel(
        padding: CGFloat = 12,
        outerPadding: CGFloat = 10,
        cornerRadius: CGFloat = 16
    ) -> some View {
        self
            .padding(padding)
            .background(
                AppTheme.inset,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .padding(outerPadding)
    }
}

/// Horizontal dashed divider used between insight card zones.
struct DashedRule: View {
    var body: some View {
        Line()
            .stroke(
                AppTheme.divider,
                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
            )
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}
