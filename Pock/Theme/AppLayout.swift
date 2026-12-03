//
//  AppLayout.swift
//  Pock
//

import SwiftUI

enum AppLayout {
    static let screen: CGFloat = 16
    static let screenTop: CGFloat = 6
    static let pageContentTop: CGFloat = 20
    static let screenBottom: CGFloat = 20
    static let section: CGFloat = 24
    static let detailSection: CGFloat = 16
    static let stack: CGFloat = 10
    static let card: CGFloat = 16
    static let rowV: CGFloat = 11
    static let rowH: CGFloat = 16
    static let rowGap: CGFloat = 0
    static let rowIconSpacing: CGFloat = 12
    static let radius: CGFloat = 20
    static let rowIcon: CGFloat = 32
    static let compactIcon: CGFloat = 28
    /// Category icons in transaction lists (Recent, History).
    static let listIcon: CGFloat = 24
    static let heroIcon: CGFloat = 40
    static let control: CGFloat = 30
    static let bar: CGFloat = 5
    static let emptyIcon: CGFloat = 48
    static let emptyIconSmall: CGFloat = 40
    static let emptyTile: CGFloat = 72
    static let emptyTileRadius: CGFloat = 18
    static let separatorInset: CGFloat = 60
    /// Divider inset aligning with `listIcon` transaction rows.
    static let listSeparatorInset: CGFloat = rowH + listIcon + rowIconSpacing
    /// Centered column width on iPad / regular size class.
    static let readableWidth: CGFloat = 720
    static let keypadWidth: CGFloat = 420
}

enum AppType {
    static let hero: CGFloat = 32
    static let display: CGFloat = 22
    static let title: CGFloat = 17
    static let headline: CGFloat = 15
    static let subhead: CGFloat = 12
    static let footnote: CGFloat = 13
    static let caption: CGFloat = 11
    static let amount: CGFloat = 15
}

extension View {
    func appScreenInsets() -> some View {
        padding(.horizontal, AppLayout.screen)
            .padding(.top, AppLayout.screenTop)
            .padding(.bottom, AppLayout.screenBottom)
            .appReadableWidth()
    }

    func appReadableWidth(_ maxWidth: CGFloat = AppLayout.readableWidth) -> some View {
        modifier(ReadableWidthModifier(maxWidth: maxWidth))
    }

    /// Continues a flat fill under iPhone Duo’s vertical status / tab column.
    /// Only use on solid rectangular washes — rounded shapes mirror into a notch.
    @ViewBuilder
    func appBackgroundExtension() -> some View {
        if #available(iOS 26.0, *) {
            self.backgroundExtensionEffect()
        } else {
            self
        }
    }

    func appCard(padding: CGFloat = AppLayout.card) -> some View {
        self
            .padding(padding)
            .appOutlined()
    }

    func appGrouped() -> some View {
        appOutlined()
    }

    func appOutlined() -> some View {
        let shape = RoundedRectangle(cornerRadius: AppLayout.radius, style: .continuous)
        return clipShape(shape)
            .overlay {
                shape
                    .strokeBorder(AppTheme.divider, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }

    func appRow() -> some View {
        padding(.vertical, AppLayout.rowV)
            .padding(.horizontal, AppLayout.rowH)
    }

    func appRowCard() -> some View {
        appRow()
    }

    func appRowSeparator(
        visible: Bool,
        inset: CGFloat = AppLayout.separatorInset
    ) -> some View {
        VStack(spacing: 0) {
            self
            if visible {
                Divider()
                    .padding(.leading, inset)
            }
        }
    }
}

extension RandomAccessCollection where Element: Identifiable {
    func isLast(_ element: Element) -> Bool {
        last?.id == element.id
    }
}

private struct ReadableWidthModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    var maxWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: sizeClass == .regular ? maxWidth : .infinity)
            .frame(maxWidth: .infinity)
    }
}

struct AppGrouped<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .appGrouped()
    }
}
