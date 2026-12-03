//
//  AppGlassButtonStyle.swift
//  Pock
//

import SwiftUI

/// Liquid Glass toolbar chrome; falls back to frosted fill on older OS.
/// On iOS 26+, navigation toolbars already provide glass — avoid a second rim.
struct AppGlassButtonStyle: ViewModifier {
    enum ShapeKind {
        case circle
        case capsule
    }

    var shape: ShapeKind = .circle

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
        } else {
            legacy(content)
        }
    }

    @ViewBuilder
    private func legacy(_ content: Content) -> some View {
        switch shape {
        case .circle:
            content
                .background(.ultraThinMaterial, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(.primary.opacity(0.14), lineWidth: 0.5)
                }
                .buttonStyle(.plain)
        case .capsule:
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule()
                        .strokeBorder(.primary.opacity(0.14), lineWidth: 0.5)
                }
                .buttonStyle(.plain)
        }
    }
}

extension View {
    func appGlassButton(shape: AppGlassButtonStyle.ShapeKind = .circle) -> some View {
        modifier(AppGlassButtonStyle(shape: shape))
    }
}
